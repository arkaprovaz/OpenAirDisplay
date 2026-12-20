package main

import (
	"crypto/rand"
	"crypto/subtle"
	"embed"
	"encoding/json"
	"fmt"
	"math/big"
	"net"
	"net/http"
	"sync"
	"sync/atomic"
	"time"
)

//go:embed web/*
var pages embed.FS

var nextID atomic.Uint64

type host struct {
	mu              sync.Mutex
	binding         path
	address         string
	server          *http.Server
	closed          bool
	code            string
	misses          map[string]int
	total           int
	lockedUntil     time.Time
	requireApproval bool
	pending         *approval
	slots           [maxReceivers]*peer
}

type view struct {
	Wired, Lost bool
	URL         string
	Code        string
	Wait        int
	Pending     *prompt
	Slots       [maxReceivers]slotView
}

type slotView struct {
	mode
	ID        uint64
	IP, Kind  string
	Connected bool
	Sent      uint64
}

func start(binding path, port int) (*host, error) {
	// Check both transports before committing a switch. The previous
	// listener and its peers remain untouched on any setup failure.
	probe, err := binding.udp()
	if err != nil {
		return nil, err
	}
	probe.Close()
	listener, err := binding.tcp(port)
	if err != nil {
		return nil, err
	}
	h := &host{binding: binding, address: listener.Addr().String(), requireApproval: approvalSetting}
	h.rotate()
	h.server = &http.Server{Handler: h, ReadTimeout: 6 * time.Second, WriteTimeout: 10 * time.Second, IdleTimeout: 15 * time.Second, MaxHeaderBytes: 8192}
	go func() {
		if err := h.server.Serve(listener); err != http.ErrServerClosed {
			h.stop()
		}
	}()
	return h, nil
}

func (h *host) rotate() {
	old := h.code
	for old == h.code {
		n, err := rand.Int(rand.Reader, big.NewInt(100000000))
		if err != nil {
			panic(err)
		}
		h.code = fmt.Sprintf("%08d", n)
	}
	h.misses = make(map[string]int)
	h.total = 0
	h.lockedUntil = time.Time{}
}

func (h *host) snapshot() view {
	h.mu.Lock()
	defer h.mu.Unlock()
	v := view{Wired: h.binding.wired, Lost: h.closed, URL: "http://" + h.address, Code: h.code}
	if p := h.pendingLocked(time.Now()); p != nil {
		v.Code = ""
		v.Pending = &prompt{p.id, p.ip, p.kind, p.match, int(time.Until(p.expires).Seconds()) + 1, p.decided}
	}
	if d := time.Until(h.lockedUntil); d > 0 {
		v.Wait = int(d.Seconds()) + 1
	}
	for i, p := range h.slots {
		if p != nil {
			v.Slots[i] = slotView{p.size, p.id, p.ip, p.kind, p.connected.Load(), p.sent.Load()}
		}
	}
	return v
}

func (h *host) stop() {
	h.mu.Lock()
	if h.closed {
		h.mu.Unlock()
		return
	}
	h.closed = true
	h.pending = nil
	slots := h.slots
	h.slots = [maxReceivers]*peer{}
	h.mu.Unlock()
	if h.server != nil {
		h.server.Close()
	}
	for _, p := range slots {
		if p != nil {
			p.close()
		}
	}
}

func (h *host) remove(p *peer) {
	h.mu.Lock()
	if h.slots[p.slot] == p {
		h.slots[p.slot] = nil
	}
	h.mu.Unlock()
	p.close()
}

func (h *host) checkCodeLocked(ip, code string) int {
	if h.closed {
		return 503
	}
	if time.Now().Before(h.lockedUntil) {
		return 429
	}
	if subtle.ConstantTimeCompare([]byte(h.code), []byte(code)) != 1 {
		h.total++
		h.misses[ip]++
		if h.misses[ip] >= 5 || h.total >= 10 {
			h.rotate()
			h.lockedUntil = time.Now().Add(30 * time.Second)
			return 429
		}
		return 403
	}
	h.rotate()
	for _, p := range h.slots {
		if p == nil {
			return 200
		}
	}
	return 409
}

func (h *host) allocateLocked(ip string) (*peer, int) {
	for i, p := range h.slots {
		if p == nil {
			p = &peer{id: nextID.Add(1), slot: i, ip: ip, token: rand.Text()}
			h.slots[i] = p
			return p, 200
		}
	}
	return nil, 409
}

func (h *host) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	header := w.Header()
	header.Set("Cache-Control", "no-store")
	header.Set("Referrer-Policy", "no-referrer")
	header.Set("X-Content-Type-Options", "nosniff")
	header.Set("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; media-src 'self' blob:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
	addr, _, _ := net.SplitHostPort(r.RemoteAddr)
	ip := net.ParseIP(addr)
	if !h.binding.accepts(ip) || r.Host != h.address || r.URL.RawQuery != "" {
		w.WriteHeader(403)
		return
	}
	if r.Method == "GET" {
		path := r.URL.Path
		if path == "/" {
			path = "/index.html"
		}
		mime := map[string]string{"/index.html": "text/html", "/view.js": "text/javascript", "/view.css": "text/css"}[path]
		if mime == "" {
			w.WriteHeader(404)
			return
		}
		data, err := pages.ReadFile("web" + path)
		if err != nil {
			w.WriteHeader(404)
			return
		}
		header.Set("Content-Type", mime+"; charset=utf-8")
		w.Write(data)
		return
	}
	if r.Method != "POST" || r.Header.Get("Origin") != "http://"+h.address || r.Header.Get("Content-Type") != "application/json" {
		w.WriteHeader(403)
		return
	}
	var req struct {
		Code, Offer, Token, Request, Client string
		Screen                              measurement
		Sequence                            uint64
		Reduce                              bool
	}
	if json.NewDecoder(http.MaxBytesReader(w, r.Body, 65536)).Decode(&req) != nil {
		w.WriteHeader(400)
		return
	}
	switch r.URL.Path {
	case "/request":
		if !req.Screen.valid() {
			w.WriteHeader(400)
			return
		}
		challenge, status := h.request(addr, req.Code, receiverKind(req.Client, r.UserAgent()), req.Offer, req.Screen)
		header.Set("Content-Type", "application/json")
		w.WriteHeader(status)
		if status == 202 {
			json.NewEncoder(w).Encode(challenge)
		}
	case "/approval", "/cancel":
		p, offer, status := h.poll(addr, req.Request, r.URL.Path == "/cancel")
		if p == nil {
			w.WriteHeader(status)
			return
		}
		size := p.size
		answer, err := p.connect(h, offer)
		if err != nil || r.Context().Err() != nil {
			h.remove(p)
			w.WriteHeader(422)
			return
		}
		header.Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]any{"size": size, "answer": answer, "slot": p.slot + 1, "token": p.token})
	case "/check", "/leave", "/size":
		h.mu.Lock()
		var found *peer
		for _, p := range h.slots {
			if p != nil && p.ip == addr && subtle.ConstantTimeCompare([]byte(p.token), []byte(req.Token)) == 1 {
				found = p
			}
		}
		if found != nil && r.URL.Path == "/size" {
			status := found.resize(req.Screen, req.Sequence, req.Reduce)
			size := found.size
			h.mu.Unlock()
			header.Set("Content-Type", "application/json")
			w.WriteHeader(status)
			if status == 200 {
				json.NewEncoder(w).Encode(size)
			}
			return
		}
		h.mu.Unlock()
		if found == nil {
			w.WriteHeader(410)
			return
		}
		if r.URL.Path == "/leave" {
			h.remove(found)
		}
		w.WriteHeader(204)
	default:
		w.WriteHeader(404)
	}
}
