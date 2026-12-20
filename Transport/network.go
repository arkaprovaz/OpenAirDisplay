package main

import (
	"context"
	"errors"
	"net"
	"strconv"
	"sync"
	"sync/atomic"
	"time"
)

type path struct {
	name  string
	index int
	wired bool
	lan   *net.IPNet
	state string
}

type network struct{ wifi, thunderbolt path }

func (n network) selected(wired bool) path {
	if wired {
		return n.thunderbolt
	}
	return n.wifi
}

func combine(wifi, cable path) network {
	if wifi.ready() && cable.ready() && (wifi.lan.Contains(cable.lan.IP) || cable.lan.Contains(wifi.lan.IP)) {
		// A receiver on both subnets could route the request over Wi-Fi.
		cable.state = "overlap"
	}
	return network{wifi, cable}
}

func (p path) ready() bool {
	return p.state == "ready" && p.index > 0 && p.name != "" && p.lan != nil && p.lan.IP.To4() != nil
}

func (p path) matches(q path) bool {
	return p.ready() && q.ready() && p.wired == q.wired && p.index == q.index &&
		p.name == q.name && p.lan.String() == q.lan.String()
}

func validLinkLocal(ip net.IP) bool {
	v := ip.To4()
	return v != nil && v[0] == 169 && v[1] == 254 && v[2] > 0 && v[2] < 255
}

func unicast(ip net.IP, n *net.IPNet) bool {
	ones, bits := n.Mask.Size()
	if bits != 32 || ones == 0 || ip.To4() == nil || !n.Contains(ip) {
		return false
	}
	if ones >= 31 {
		return true
	}
	base := n.IP.Mask(n.Mask)
	if base.Equal(ip) {
		return false
	}
	for i, b := range ip.To4() {
		if b|n.Mask[i] != 255 {
			return true
		}
	}
	return false
}

func validAddress(wired bool, n *net.IPNet) bool {
	if n == nil || !unicast(n.IP, n) {
		return false
	}
	ones, _ := n.Mask.Size()
	if ones == 32 {
		return false
	}
	if wired && validLinkLocal(n.IP) {
		return ones == 16
	}
	if !n.IP.IsPrivate() {
		return false
	}
	// Refuse masks extending beyond the relevant RFC 1918 block.
	switch n.IP.To4()[0] {
	case 10:
		return ones >= 8
	case 172:
		return ones >= 12
	case 192:
		return ones >= 16
	}
	return false
}

func (p path) accepts(ip net.IP) bool {
	if p.lan == nil || !unicast(ip, p.lan) {
		return false
	}
	if p.lan.IP.IsPrivate() {
		return ip.IsPrivate()
	}
	return p.wired && validLinkLocal(p.lan.IP) && validLinkLocal(ip)
}

func selectPath(iface net.Interface, carrier, wired bool, addresses []net.Addr) path {
	p := path{name: iface.Name, index: iface.Index, wired: wired, state: "unplugged"}
	if !carrier || iface.Flags&net.FlagUp == 0 || iface.Flags&net.FlagBroadcast == 0 || iface.Flags&net.FlagLoopback != 0 {
		return p
	}
	p.state = "address"
	for _, addr := range addresses {
		n, ok := addr.(*net.IPNet)
		if !ok || !validAddress(wired, n) {
			continue
		}
		p.state = "ready"
		p.lan = n
		if n.IP.IsPrivate() {
			break
		}
	}
	return p
}

func (p path) udp() (net.PacketConn, error) {
	if !p.ready() {
		return nil, errors.New("interface unavailable")
	}
	c := p.config()
	return c.ListenPacket(context.Background(), "udp4", net.JoinHostPort(p.lan.IP.String(), "0"))
}

func (p path) tcp(port int) (net.Listener, error) {
	if !p.ready() {
		return nil, errors.New("interface unavailable")
	}
	c := p.config()
	return c.Listen(context.Background(), "tcp4", net.JoinHostPort(p.lan.IP.String(), strconv.Itoa(port)))
}

var monitorOnce sync.Once
var latest atomic.Pointer[network]

func paths() network {
	monitorOnce.Do(func() {
		initial := scanNetwork()
		latest.Store(&initial)
		go func() {
			for range time.Tick(time.Second) {
				// Take the reference before scanning. A simultaneous switch
				// must not invalidate the newly selected interface.
				control.Lock()
				h := active
				control.Unlock()
				n := scanNetwork()
				latest.Store(&n)
				if h != nil {
					h.checkPath(n)
				}
			}
		}()
	})
	return *latest.Load()
}

func (h *host) checkPath(n network) {
	if !h.binding.matches(n.selected(h.binding.wired)) {
		h.stop()
	}
}
