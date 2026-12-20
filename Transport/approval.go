package main

import (
	"crypto/rand"
	"crypto/subtle"
	"fmt"
	"math/big"
	"strings"
	"time"
)

// Only one live challenge, with the offer frozen before the host sees it.
// No peer, session token, signaling answer or slot exists until the host
// explicitly approves and that requester returns to claim the decision.
const approvalTTL = 45 * time.Second
const pollTTL = 5 * time.Second

type approval struct {
	id                             uint64
	ip, kind, ticket, match, offer string
	screen                         measurement
	expires, lastSeen              time.Time
	decided, allowed               bool
}
type prompt struct {
	ID              uint64
	IP, Kind, Match string
	Seconds         int
	Decided         bool
}
type challenge struct {
	Request string `json:"request"`
	Match   string `json:"match"`
}

func (h *host) pendingLocked(now time.Time) *approval {
	p := h.pending
	if p != nil && (h.closed || !now.Before(p.expires) || now.Sub(p.lastSeen) >= pollTTL) {
		h.pending = nil
	}
	return h.pending
}

func (h *host) request(ip, code, kind, offer string, screen measurement) (challenge, int) {
	h.mu.Lock()
	defer h.mu.Unlock()
	now := time.Now()
	if h.pendingLocked(now) != nil {
		return challenge{}, 423
	}
	if status := h.checkCodeLocked(ip, code); status != 200 {
		return challenge{}, status
	}
	if !screen.valid() || strings.Count(offer, "\nm=") != 1 || !strings.Contains(offer, "\nm=video ") ||
		!strings.Contains(offer, "a=recvonly") || strings.Contains(offer, "a=candidate:") {
		return challenge{}, 422
	}
	n, err := rand.Int(rand.Reader, big.NewInt(10000))
	if err != nil {
		return challenge{}, 503
	}
	p := &approval{id: nextID.Add(1), ip: ip, kind: kind, ticket: rand.Text(), match: fmt.Sprintf("%04d", n),
		offer: offer, screen: screen, expires: now.Add(approvalTTL), lastSeen: now}
	if !h.requireApproval {
		p.match = ""
		p.decided = true
		p.allowed = true
	}
	h.pending = p
	return challenge{p.ticket, p.match}, 202
}

// Local only. There is intentionally no HTTP endpoint for this operation.
func (h *host) decide(id uint64, allow bool) bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	p := h.pendingLocked(time.Now())
	if p == nil || p.id != id || p.decided {
		return false
	}
	p.decided = true
	p.allowed = allow
	return true
}

func (h *host) poll(ip, ticket string, cancel bool) (*peer, string, int) {
	h.mu.Lock()
	defer h.mu.Unlock()
	now := time.Now()
	p := h.pendingLocked(now)
	if p == nil || ip != p.ip || subtle.ConstantTimeCompare([]byte(ticket), []byte(p.ticket)) != 1 {
		return nil, "", 410
	}
	if cancel {
		h.pending = nil
		return nil, "", 204
	}
	if !p.decided {
		p.lastSeen = now
		return nil, "", 202
	}
	h.pending = nil
	if !p.allowed {
		return nil, "", 401
	}
	peer, status := h.allocateLocked(ip)
	if peer != nil {
		peer.kind = p.kind
		peer.request = p.screen
		peer.size = p.screen.fit(fullBudget)
	}
	return peer, p.offer, status
}

// Fixed labels only. These are useful hints, never proof of identity.
// No device hostname, raw user-agent or free-form label is retained.
func receiverKind(client, agent string) string {
	if client == "Mac app" {
		return "Mac app"
	}
	browser := "Browser"
	switch {
	case strings.Contains(agent, "Edg/"):
		browser = "Edge"
	case strings.Contains(agent, "Firefox/"):
		browser = "Firefox"
	case strings.Contains(agent, "Chrome/"):
		browser = "Chrome"
	case strings.Contains(agent, "Safari/"):
		browser = "Safari"
	}
	switch {
	case strings.Contains(agent, "Windows NT"):
		return browser + " on Windows"
	case strings.Contains(agent, "Macintosh"):
		return browser + " on Mac"
	case strings.Contains(agent, "Linux") && !strings.Contains(agent, "Android"):
		return browser + " on Linux"
	}
	return browser
}

func (h *host) setApproval(enabled bool) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.requireApproval != enabled {
		h.requireApproval = enabled
		h.pending = nil
	}
}
