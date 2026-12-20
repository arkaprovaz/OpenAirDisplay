package main

import (
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

func TestHostApproval(t *testing.T) {
	const ip = "192.168.5.21"
	const offer = "v=0\r\nm=video 9 UDP/TLS/RTP/SAVPF 96\r\na=recvonly\r\n"
	screen := measurement{1920, 1080, 1}
	h := testHost()
	begin := func() challenge {
		old := h.code
		c, status := h.request(ip, old, "Mac app", offer, screen)
		if status != 202 || c.Request == "" || h.code == old || h.snapshot().Code != "" {
			t.Fatal("challenge or rotation")
		}
		return c
	}
	if _, s := h.request(ip, "bad", "", offer, screen); s != 403 || h.pending != nil {
		t.Fatal("bad code prompted")
	}
	auto := begin()
	if auto.Match != "" {
		t.Fatal("default should not prompt")
	}
	first, _, status := h.poll(ip, auto.Request, false)
	if status != 200 || first.kind != "Mac app" {
		t.Fatal("auto join")
	}
	h.setApproval(true)
	for _, op := range []string{"deny", "expire", "idle", "cancel", "toggle", "allow"} {
		c := begin()
		pending := h.snapshot().Pending
		if pending == nil || pending.Decided || len(c.Match) != 4 || pending.Match != c.Match || pending.IP != ip {
			t.Fatal("prompt")
		}
		id := pending.ID
		if _, s := h.request(ip, h.code, "", offer, screen); s != 423 {
			t.Fatal("concurrent request")
		}
		if _, _, s := h.poll(ip, "invalid", false); s != 410 {
			t.Fatal("invalid ticket")
		}
		if _, _, s := h.poll("192.168.5.99", c.Request, false); s != 410 {
			t.Fatal("other IP")
		}
		if p, answer, s := h.poll(ip, c.Request, false); s != 202 || p != nil || answer != "" || h.slots[1] != nil || h.decide(id-1, true) {
			t.Fatal("access before approval")
		}
		switch op {
		case "deny":
			if !h.decide(id, false) || h.decide(id, true) {
				t.Fatal("overrode denial")
			}
			if _, _, s := h.poll(ip, c.Request, false); s != 401 {
				t.Fatal("denial")
			}
		case "expire":
			h.pending.expires = time.Now()
		case "idle":
			h.pending.lastSeen = time.Now().Add(-6 * time.Second)
		case "cancel":
			if _, _, s := h.poll(ip, c.Request, true); s != 204 {
				t.Fatal("cancellation")
			}
		case "toggle":
			h.setApproval(false)
			h.setApproval(true)
		case "allow":
			if !h.decide(id, true) || h.decide(id, true) {
				t.Fatal("decision reuse")
			}
			var successes atomic.Int32
			var wg sync.WaitGroup
			for range 5 {
				wg.Go(func() {
					p, o, s := h.poll(ip, c.Request, false)
					if s == 200 && p != nil && o == offer && p.token != c.Request {
						successes.Add(1)
					}
				})
			}
			wg.Wait()
			if successes.Load() != 1 {
				t.Fatal("claim reuse")
			}
		}
		if h.decide(id, true) {
			t.Fatal("stale decision")
		}
		if _, _, s := h.poll(ip, c.Request, false); s != 410 || h.slots[0] != first {
			t.Fatal("replay or disruption")
		}
	}
	last := begin()
	h.stop()
	if _, _, s := h.poll(ip, last.Request, false); s != 410 || h.pending != nil {
		t.Fatal("stop")
	}
}

func TestFixedLabels(t *testing.T) {
	if receiverKind("fake\nname", "Chrome/11 Windows NT") != "Chrome on Windows" ||
		receiverKind("", "unknown\nname") != "Browser" || receiverKind("Mac app", "") != "Mac app" {
		t.Fatal("unexpected client identity")
	}
}
