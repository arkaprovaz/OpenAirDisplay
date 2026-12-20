package main

/*
#include <stdint.h>
*/
import "C"

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"sync/atomic"
	"time"
	"unsafe"

	"github.com/pion/ice/v4"
	"github.com/pion/rtcp"
	"github.com/pion/rtp/codecs"
	"github.com/pion/webrtc/v4"
)

// Only the synthetic test build enables self-pairing on an ephemeral port.
var syntheticReceiver bool

type destination struct {
	binding path
	ip      net.IP
	origin  string
}

func destinationFor(raw string, n network, test bool) (destination, bool) {
	raw = strings.TrimSpace(raw)
	if !strings.Contains(raw, "://") {
		raw = "http://" + raw
	}
	u, err := url.Parse(raw)
	if err != nil || u.Scheme != "http" || u.User != nil || u.Opaque != "" ||
		(u.Path != "" && u.Path != "/") || u.RawQuery != "" || u.ForceQuery || u.Fragment != "" || strings.ContainsAny(raw, "#%") {
		return destination{}, false
	}
	port := u.Port()
	if port == "" {
		port = "8787"
	}
	ip := net.ParseIP(u.Hostname()).To4()
	if ip == nil || ip.String() != u.Hostname() || (u.Host != ip.String() && u.Host != ip.String()+":"+port) {
		return destination{}, false
	}
	for _, b := range []path{n.wifi, n.thunderbolt} {
		if !b.ready() || !b.accepts(ip) {
			continue
		}
		if test {
			if !ip.Equal(b.lan.IP) || port == "8787" {
				continue
			}
		} else if port != "8787" || ip.Equal(b.lan.IP) {
			continue
		}
		return destination{b, ip, "http://" + net.JoinHostPort(ip.String(), port)}, true
	}
	return destination{}, false
}

// Sign encodes the interface type. Zero means the address cannot be used.
//
//export OAClientRoute
func OAClientRoute(raw *C.char) C.int {
	dest, ok := destinationFor(C.GoString(raw), paths(), syntheticReceiver)
	if !ok {
		return 0
	}
	if dest.binding.wired {
		return -C.int(dest.binding.index)
	}
	return C.int(dest.binding.index)
}

//export OAHostIndex
func OAHostIndex() C.int {
	control.Lock()
	defer control.Unlock()
	if active == nil {
		return 0
	}
	return C.int(active.binding.index)
}

type clientView struct {
	State, Message string
	Slot           int
}
type receiver struct {
	id      uint64
	dest    destination
	lock    sync.Mutex
	view    clientView
	frames  chan []byte
	resize  chan measurement
	ctx     context.Context
	cancel  context.CancelFunc
	refresh atomic.Bool
	http    *http.Client
}

var currentReceiver atomic.Pointer[receiver]
var rxSerial atomic.Uint64

const maxAccessUnit = 8 << 20

func (r *receiver) state(state, message string, slot int) {
	r.lock.Lock()
	defer r.lock.Unlock()
	r.view = clientView{state, message, slot}
}
func (r *receiver) fail(message string) {
	r.lock.Lock()
	if r.view.State != "error" {
		r.view = clientView{State: "error", Message: message}
	}
	r.lock.Unlock()
	r.cancel()
}

//export OAClientConnect
func OAClientConnect(raw, code *C.char, width, height C.int, dpr C.double) C.uint64_t {
	dest, ok := destinationFor(C.GoString(raw), paths(), syntheticReceiver)
	m := measurement{int(width), int(height), float64(dpr)}
	pass := C.GoString(code)
	if !ok || !m.valid() || len(pass) != 8 || strings.Trim(pass, "0123456789") != "" {
		return 0
	}
	ctx, cancel := context.WithCancel(context.Background())
	r := &receiver{id: rxSerial.Add(1), dest: dest, ctx: ctx, cancel: cancel, frames: make(chan []byte, 3), resize: make(chan measurement, 1)}
	r.state("joining", "", 0)
	if old := currentReceiver.Swap(r); old != nil {
		old.cancel()
	}
	go r.run(pass, m)
	return C.uint64_t(r.id)
}

//export OAClientStatus
func OAClientStatus(id C.uint64_t) *C.char {
	r := currentReceiver.Load()
	if r == nil || r.id != uint64(id) {
		return nil
	}
	r.lock.Lock()
	defer r.lock.Unlock()
	b, _ := json.Marshal(r.view)
	return C.CString(string(b))
}

//export OAClientLeave
func OAClientLeave(id C.uint64_t) {
	r := currentReceiver.Load()
	if r != nil && r.id == uint64(id) && currentReceiver.CompareAndSwap(r, nil) {
		r.cancel()
	}
}

//export OAClientResize
func OAClientResize(id C.uint64_t, width, height C.int, dpr C.double) {
	r := currentReceiver.Load()
	m := measurement{int(width), int(height), float64(dpr)}
	if r == nil || r.id != uint64(id) || !m.valid() {
		return
	}
	select {
	case <-r.resize:
	default:
	}
	select {
	case r.resize <- m:
	default:
	}
}

//export OAClientRead
func OAClientRead(id C.uint64_t, buf unsafe.Pointer, capacity C.int) C.int {
	r := currentReceiver.Load()
	if r == nil || r.id != uint64(id) || r.ctx.Err() != nil {
		return -1
	}
	select {
	case data := <-r.frames:
		if len(data) > int(capacity) || buf == nil {
			r.refresh.Store(true)
			return 0
		}
		return C.int(copy(unsafe.Slice((*byte)(buf), len(data)), data))
	case <-time.After(300 * time.Millisecond):
		return 0
	case <-r.ctx.Done():
		return -1
	}
}

//export OAClientKey
func OAClientKey(id C.uint64_t) {
	if r := currentReceiver.Load(); r != nil && r.id == uint64(id) {
		r.refresh.Store(true)
	}
}

// Keep HTTP on the same interface as ICE. No proxy, redirects, hostnames,
// remote scripts, server-supplied addresses or URLs are used here.
func (r *receiver) post(ctx context.Context, route string, payload any, result any) int {
	body, _ := json.Marshal(payload)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, r.dest.origin+route, bytes.NewReader(body))
	if err != nil {
		return 0
	}
	req.Header.Set("Origin", r.dest.origin)
	req.Header.Set("Content-Type", "application/json")
	res, err := r.http.Do(req)
	if err != nil {
		return 0
	}
	defer res.Body.Close()
	if (res.StatusCode == 200 || (res.StatusCode == 202 && route == "/request")) && result != nil {
		if json.NewDecoder(io.LimitReader(res.Body, 65536)).Decode(result) != nil {
			return 0
		}
	}
	return res.StatusCode
}
func (r *receiver) run(code string, m measurement) {
	b := r.dest.binding
	dial := net.Dialer{LocalAddr: &net.TCPAddr{IP: b.lan.IP}, Control: b.config().Control, Timeout: 4 * time.Second}
	r.http = &http.Client{Transport: &http.Transport{DialContext: dial.DialContext, DisableCompression: true, MaxResponseHeaderBytes: 8192}, Timeout: 7 * time.Second,
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	defer r.http.CloseIdleConnections()
	defer r.cancel()
	sock, err := b.udp()
	if err != nil {
		r.fail("Can’t use this network. Check Local Network access.")
		return
	}
	mux := ice.NewUDPMuxDefault(ice.UDPMuxParams{UDPConn: clientSocket{sock, r.dest.ip}})
	defer mux.Close()
	var settings webrtc.SettingEngine
	settings.SetICEMulticastDNSMode(ice.MulticastDNSModeDisabled)
	settings.SetICEUDPMux(mux)
	settings.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	settings.SetIPFilter(b.lan.IP.Equal)
	settings.SetInterfaceFilter(func(name string) bool { return name == b.name })
	settings.SetRemoteIPFilter(r.dest.ip.Equal)
	settings.SetICETimeouts(6*time.Second, 12*time.Second, 2*time.Second)
	pc, err := webrtc.NewAPI(webrtc.WithSettingEngine(settings)).NewPeerConnection(webrtc.Configuration{})
	const negotiation = "Couldn’t set up video. Check the host and use its current code."
	if err != nil {
		r.fail(negotiation)
		return
	}
	defer pc.Close()
	var accepted atomic.Bool
	pc.OnTrack(func(t *webrtc.TrackRemote, _ *webrtc.RTPReceiver) {
		if !accepted.CompareAndSwap(false, true) || t.Kind() != webrtc.RTPCodecTypeVideo || !strings.EqualFold(t.Codec().MimeType, webrtc.MimeTypeH264) {
			r.fail(negotiation)
			return
		}
		r.receive(pc, t)
	})
	var slot atomic.Int32
	pc.OnConnectionStateChange(func(s webrtc.PeerConnectionState) {
		if r.ctx.Err() != nil {
			return
		}
		switch s {
		case webrtc.PeerConnectionStateConnected:
			r.state("connected", "", int(slot.Load()))
		case webrtc.PeerConnectionStateDisconnected, webrtc.PeerConnectionStateFailed:
			r.fail("The display disconnected. Check the host address and join with a new code.")
		}
	})
	if _, err = pc.AddTransceiverFromKind(webrtc.RTPCodecTypeVideo, webrtc.RTPTransceiverInit{Direction: webrtc.RTPTransceiverDirectionRecvonly}); err != nil {
		r.fail(negotiation)
		return
	}
	offer, err := pc.CreateOffer(nil)
	if err != nil || pc.SetLocalDescription(offer) != nil {
		r.fail(negotiation)
		return
	}
	var reply struct {
		Answer, Token string
		Slot          int
	}
	var c challenge
	status := r.post(r.ctx, "/request", map[string]any{"client": "Mac app", "offer": offer.SDP, "screen": m, "code": code}, &c)
	code = ""
	if status != 202 || len(c.Request) < 8 || len(c.Request) > 128 || (c.Match != "" && len(c.Match) != 4) || strings.Trim(c.Match, "0123456789") != "" {
		msg := map[int]string{403: "That code didn’t match. Check the current code on the host.", 409: "All displays are in use. Disconnect one on the host first.", 422: negotiation, 423: "Another request is pending. Wait, then use the new code.", 429: "Too many attempts. Wait 30 seconds, then use the new code.", 404: "Update the host to OpenAirDisplay 0.4 or later."}[status]
		if msg == "" {
			msg = "Can’t reach the host. Check its address, network and Local Network access."
		}
		r.fail(msg)
		return
	}
	task := map[string]string{"request": c.Request}
	defer func() {
		if task != nil {
			ctx, cancel := context.WithTimeout(context.Background(), time.Second)
			defer cancel()
			r.post(ctx, "/cancel", task, nil)
		}
	}()
	if c.Match != "" {
		r.state("waiting", c.Match, 0)
	}
	deadline := time.Now().Add(approvalTTL)
	delay := 450 * time.Millisecond
	if c.Match == "" {
		delay = 0
	}
	for status == 202 {
		select {
		case <-r.ctx.Done():
			return
		case <-time.After(delay):
		}
		if time.Now().After(deadline) || !b.matches(paths().selected(b.wired)) {
			status = 410
			break
		}
		delay = 450 * time.Millisecond
		status = r.post(r.ctx, "/approval", task, &reply)
	}
	if status != 200 {
		msg := "The request expired or the host disconnected. Use a fresh code."
		if status == 401 {
			msg = "The host declined this request. Check with the host before trying again."
		}
		if status == 422 {
			msg = negotiation
		}
		r.fail(msg)
		return
	}
	task = nil
	r.state("joining", "", 0)
	if len(reply.Token) < 8 || len(reply.Token) > 128 || reply.Slot < 1 || reply.Slot > maxReceivers {
		r.fail(negotiation)
		return
	}
	defer func() {
		ctx, cancel := context.WithTimeout(context.Background(), time.Second)
		defer cancel()
		r.post(ctx, "/leave", map[string]string{"token": reply.Token}, nil)
	}()
	slot.Store(int32(reply.Slot))
	if !onlyHostCandidates(reply.Answer, r.dest.ip) || strings.Count(reply.Answer, "\nm=") != 1 || !strings.Contains(reply.Answer, "\nm=video ") ||
		!strings.Contains(reply.Answer, "a=sendonly") || pc.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeAnswer, SDP: reply.Answer}) != nil {
		r.fail(negotiation)
		return
	}
	timer := time.NewTicker(time.Second)
	defer timer.Stop()
	var seq uint64
	var missed int
	desired := m
	for {
		select {
		case <-r.ctx.Done():
			return
		case desired = <-r.resize:
		case <-timer.C:
			if !b.matches(paths().selected(b.wired)) {
				r.fail("The local network changed. Reconnect using the current host address.")
				return
			}
			if desired != m {
				seq++
				status = r.post(r.ctx, "/size", map[string]any{"token": reply.Token, "sequence": seq, "screen": desired}, nil)
				if status == 200 {
					m = desired
				}
				if status == 429 {
					continue
				}
			} else {
				status = r.post(r.ctx, "/check", map[string]string{"token": reply.Token}, nil)
			}
			if status == 200 || status == 204 {
				missed = 0
				continue
			}
			missed++
			if status == 410 || missed >= 2 {
				r.fail("The host ended this display or is unreachable. Check the address and reconnect.")
				return
			}
		}
	}
}

// Assemble length-prefixed AVC samples at the marker packet. Bound all
// intermediate data and ask for a fresh IDR after loss or decoder backpressure.
func (r *receiver) receive(pc *webrtc.PeerConnection, t *webrtc.TrackRemote) {
	var last uint16
	var timestamp uint32
	var started, bad, waiting bool
	var sample []byte
	var total int
	var lastPLI time.Time
	var dep codecs.H264Packet
	reset := func() {
		sample = nil
		total = 0
		dep = codecs.H264Packet{IsAVC: true}
	}
	request := func() {
		waiting = true
		if time.Since(lastPLI) > 250*time.Millisecond {
			lastPLI = time.Now()
			_ = pc.WriteRTCP([]rtcp.Packet{&rtcp.PictureLossIndication{MediaSSRC: uint32(t.SSRC())}})
		}
	}
	reset()
	for r.ctx.Err() == nil {
		pkt, _, err := t.ReadRTP()
		if err != nil {
			if r.ctx.Err() == nil {
				r.fail("The video stream ended. Reconnect using a fresh code.")
			}
			return
		}
		if started && (pkt.SequenceNumber != last+1 || (timestamp != pkt.Timestamp && total != 0)) {
			bad = true
			reset()
			request()
		}
		last, timestamp, started = pkt.SequenceNumber, pkt.Timestamp, true
		if r.refresh.Swap(false) {
			request()
		}
		total += len(pkt.Payload)
		if total > maxAccessUnit {
			bad = true
		}
		if !bad {
			unit, e := dep.Unmarshal(pkt.Payload)
			if e != nil || len(unit)+len(sample) > maxAccessUnit {
				bad = true
			} else {
				sample = append(sample, unit...)
			}
		}
		if !pkt.Marker {
			continue
		}
		if bad || len(sample) < 5 {
			request()
		} else {
			if waiting && (sample[4]&31) == 7 {
				waiting = false
			}
			if waiting {
				request()
			} else {
				select {
				case r.frames <- sample:
				default:
					request()
				}
			}
		}
		bad = false
		reset()
	}
}
