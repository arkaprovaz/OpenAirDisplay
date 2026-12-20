package main

import (
	"fmt"
	"net"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// Test setup for fixtures that start with already authorized peers.
func (h *host) reserve(ip, code string) (*peer, int) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if status := h.checkCodeLocked(ip, code); status != 200 {
		return nil, status
	}
	return h.allocateLocked(ip)
}

func testHost() *host {
	h := &host{binding: path{lan: &net.IPNet{IP: net.IPv4(192, 168, 5, 7), Mask: net.CIDRMask(24, 32)}}, address: "192.168.5.7:8787"}
	h.rotate()
	return h
}

func TestRateLimit(t *testing.T) {
	for _, distributed := range []bool{true, false} {
		h := testHost()
		old := h.code
		limit := 5
		if distributed {
			limit = 10
		}
		for i := 1; i <= limit; i++ {
			ip := "192.168.5.20"
			if distributed {
				ip = fmt.Sprintf("192.168.5.%d", i)
			}
			_, status := h.reserve(ip, "invalid")
			if (i < limit && status != 403) || (i == limit && status != 429) {
				t.Fatal(i, status)
			}
		}
		if old == h.code || h.snapshot().Wait == 0 {
			t.Fatal("missing rotation or timer")
		}
		if _, status := h.reserve("192.168.5.39", h.code); status != 429 {
			t.Fatal(status)
		}
		h.lockedUntil = time.Now().Add(-time.Second)
		if _, status := h.reserve("192.168.5.39", h.code); status != 200 {
			t.Fatal(status)
		}
	}
}

func TestOnlyOneWinner(t *testing.T) {
	h := testHost()
	old := h.code
	var winners atomic.Int32
	var wg sync.WaitGroup
	for i := 0; i < 4; i++ {
		wg.Go(func() {
			if p, status := h.reserve("192.168.5.20", old); status == 200 && p != nil {
				winners.Add(1)
			}
		})
	}
	wg.Wait()
	if winners.Load() != 1 {
		t.Fatal("concurrent code reuse")
	}
	first := h.slots[0]
	second, s := h.reserve("192.168.5.21", h.code)
	if s != 200 || first.id == second.id || first.token == second.token || first.slot == second.slot {
		t.Fatal("session collision")
	}
	third, s := h.reserve(first.ip, h.code)
	if s != 200 || third.slot != 2 || third.token == first.token || third.id == second.id {
		t.Fatal("third reservation")
	}
	if _, s = h.reserve("192.168.5.22", h.code); s != 409 {
		t.Fatal(s)
	}
	h.remove(first)
	replacement, _ := h.reserve("192.168.5.22", h.code)
	h.remove(first)
	if h.slots[0] != replacement || h.slots[1] != second || h.slots[2] != third || first.id == replacement.id {
		t.Fatal("stale cleanup")
	}
}

func TestRequestBoundaries(t *testing.T) {
	h := testHost()
	p, _ := h.reserve("192.168.5.20", h.code)
	origin := "http://" + h.address
	request := func(method, path, host, source, site, body string) int {
		r := httptest.NewRequest(method, path, strings.NewReader(body))
		r.Host = host
		r.RemoteAddr = source + ":51234"
		r.Header.Set("Content-Type", "application/json")
		r.Header.Set("Origin", site)
		recorder := httptest.NewRecorder()
		h.ServeHTTP(recorder, r)
		if strings.Contains(recorder.Body.String(), h.code) || strings.Contains(recorder.Body.String(), p.token) {
			t.Fatal("secret exposed")
		}
		return recorder.Code
	}
	for _, path := range []string{"/", "/view.js", "/view.css"} {
		if request("GET", path, h.address, p.ip, "", "") != 200 {
			t.Fatal("missing asset")
		}
	}
	if request("GET", "/", h.address, "10.10.10.10", "", "") != 403 ||
		request("GET", "/", h.address, "203.0.113.8", "", "") != 403 ||
		request("GET", "/", "elsewhere.invalid", p.ip, "", "") != 403 ||
		request("POST", "/request", h.address, p.ip, "https://elsewhere.invalid", "{}") != 403 {
		t.Fatal("request policy")
	}
	body := fmt.Sprintf(`{"token":%q}`, p.token)
	if request("POST", "/leave", h.address, "192.168.5.21", origin, body) != 410 ||
		request("POST", "/check", h.address, p.ip, origin, "{}") != 410 ||
		request("POST", "/check", h.address, p.ip, origin, body) != 204 ||
		request("POST", "/leave", h.address, p.ip, origin, body) != 204 ||
		request("POST", "/check", h.address, p.ip, origin, body) != 410 {
		t.Fatal("authorization failure")
	}
	if request("POST", "/request", h.address, p.ip, origin, fmt.Sprintf(`{"code":%q,"offer":"bad","screen":{"width":1920,"height":1080,"dpr":1}}`, h.code)) != 422 ||
		h.slots[0] != nil {
		t.Fatal("bad offer leaked a slot")
	}
}
