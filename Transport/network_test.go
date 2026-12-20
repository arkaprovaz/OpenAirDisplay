package main

import (
	"errors"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"syscall"
	"testing"
	"time"

	"github.com/pion/ice/v4"
	"github.com/pion/webrtc/v4"
	"golang.org/x/sys/unix"
)

func fixture(wired, carrier bool, addrs ...string) path {
	iface := net.Interface{Name: "en0", Index: 2, Flags: net.FlagUp | net.FlagBroadcast | net.FlagRunning}
	if wired {
		iface.Name = "bridge0"
		iface.Index = 9
	}
	var addresses []net.Addr
	for _, cidr := range addrs {
		ip, n, err := net.ParseCIDR(cidr)
		if err != nil {
			panic(err)
		}
		n.IP = ip
		addresses = append(addresses, n)
	}
	return selectPath(iface, carrier, wired, addresses)
}

func TestCarrierAndAddress(t *testing.T) {
	inactive := fixture(true, false, "169.254.88.88/16")
	pending := fixture(true, true, "fe80::1/64")
	if inactive.state != "unplugged" || pending.state != "address" {
		t.Fatal("carrier detection")
	}
	for _, bad := range []string{"169.254.0.1/16", "169.254.255.33/16", "169.254.10.2/24", "192.168.1.0/24", "192.168.1.255/24", "10.1.2.3/32", "192.168.2.1/8", "127.0.0.1/8", "203.0.113.8/24", "100.64.5.1/10"} {
		if fixture(true, true, bad).ready() {
			t.Fatalf("accepted %s", bad)
		}
	}
	if fixture(false, true, "169.254.2.2/16").ready() {
		t.Fatal("Wi-Fi accepted link-local")
	}
	bridge := fixture(true, true, "169.254.82.5/16", "10.54.1.2/24")
	if !bridge.ready() || !bridge.lan.IP.Equal(net.ParseIP("10.54.1.2")) {
		t.Fatal("private preference")
	}
	if !bridge.accepts(net.ParseIP("10.54.1.3")) || bridge.accepts(net.ParseIP("10.54.2.3")) || bridge.accepts(net.ParseIP("10.54.1.255")) {
		t.Fatal("subnet boundary")
	}
	if !fixture(true, true, "172.19.13.0/31").accepts(net.ParseIP("172.19.13.1")) {
		t.Fatal("point-to-point subnet")
	}
	if combine(fixture(false, true, "10.54.1.5/16"), bridge).thunderbolt.state != "overlap" {
		t.Fatal("overlapping paths")
	}
}

func TestLinkLocalHTTP(t *testing.T) {
	h := testHost()
	h.binding = fixture(true, true, "169.254.52.33/16")
	h.address = "169.254.52.33:8787"
	call := func(source, method, route, body string) int {
		r := httptest.NewRequest(method, route, strings.NewReader(body))
		r.Host = h.address
		r.RemoteAddr = net.JoinHostPort(source, "45998")
		r.Header.Set("Content-Type", "application/json")
		r.Header.Set("Origin", "http://"+h.address)
		response := httptest.NewRecorder()
		h.ServeHTTP(response, r)
		return response.Code
	}
	for _, test := range []struct {
		ip     string
		status int
	}{
		{"169.254.1.0", 200}, {"169.254.254.255", 200}, {"169.254.0.8", 403},
		{"169.254.255.8", 403}, {"192.168.72.56", 403}, {"203.0.113.17", 403},
	} {
		if got := call(test.ip, "GET", "/", ""); got != test.status {
			t.Fatalf("%s got %d", test.ip, got)
		}
	}
	if call("169.254.88.5", "POST", "/request", `{"screen":{"width":1920,"height":1080,"dpr":1},"code":"wrong"}`) != 403 ||
		h.total != 1 || h.slots[0] != nil {
		t.Fatal("link-local auth")
	}
	p, _ := h.reserve("169.254.88.5", h.code)
	body := `{"token":"` + p.token + `"}`
	if call(p.ip, "POST", "/check", body) != 204 || call("169.254.88.9", "POST", "/check", body) != 410 ||
		call("192.168.72.56", "POST", "/check", body) != 403 {
		t.Fatal("token/IP boundary")
	}
}

func TestLossStopsOnlySelectedPath(t *testing.T) {
	wifi := fixture(false, true, "192.168.72.40/24")
	bridge := fixture(true, true, "169.254.16.3/16")
	for _, changed := range []path{
		fixture(true, false, "169.254.16.3/16"), fixture(true, true, "169.254.16.4/16"),
		fixture(true, true), fixture(true, true, "10.1.2.3/24"),
		{name: bridge.name, index: 12, wired: true, state: "ready", lan: bridge.lan},
	} {
		h := testHost()
		h.binding = bridge
		h.server = &http.Server{}
		first, _ := h.reserve("169.254.16.1", h.code)
		second, _ := h.reserve("169.254.16.2", h.code)
		third, _ := h.reserve(first.ip, h.code)
		h.checkPath(combine(path{}, bridge))
		if h.closed {
			t.Fatal("unrelated Wi-Fi loss stopped bridge")
		}
		h.checkPath(combine(wifi, changed))
		if !h.closed || !first.closed || !second.closed || !third.closed || !h.snapshot().Lost {
			t.Fatal("did not fail closed")
		}
		if _, status := h.reserve(first.ip, h.code); status != 503 {
			t.Fatal("joined dead link")
		}
	}
	h := testHost()
	h.server = &http.Server{}
	h.binding = wifi
	h.checkPath(combine(wifi, bridge))
	if h.closed || h.binding.wired {
		t.Fatal("automatic switch")
	}
	h.checkPath(combine(path{}, bridge))
	if !h.closed {
		t.Fatal("Wi-Fi loss ignored")
	}
}

// Two in-memory endpoints emulate a direct cable. Only packets addressed
// to the opposite end can cross. Neither endpoint opens a system socket.
type bridgeSocket struct {
	addr  *net.UDPAddr
	other *bridgeSocket
	in    chan []byte
	done  chan struct{}
	once  sync.Once
}

func (d *bridgeSocket) LocalAddr() net.Addr { return d.addr }
func (d *bridgeSocket) Close() error        { d.once.Do(func() { close(d.done) }); return nil }
func (d *bridgeSocket) ReadFrom(b []byte) (int, net.Addr, error) {
	select {
	case packet := <-d.in:
		return copy(b, packet), d.other.addr, nil
	case <-d.done:
		return 0, nil, net.ErrClosed
	}
}
func (d *bridgeSocket) WriteTo(b []byte, to net.Addr) (int, error) {
	if to.String() != d.other.addr.String() {
		return 0, errors.New("off bridge")
	}
	select {
	case d.other.in <- append([]byte(nil), b...):
		return len(b), nil
	case <-d.done:
		return 0, net.ErrClosed
	case <-d.other.done:
		return 0, net.ErrClosed
	}
}
func (d *bridgeSocket) SetDeadline(time.Time) error      { return nil }
func (d *bridgeSocket) SetReadDeadline(time.Time) error  { return nil }
func (d *bridgeSocket) SetWriteDeadline(time.Time) error { return nil }

func TestBridgeICE(t *testing.T) {
	for _, test := range []struct{ address, client string }{{"169.254.2.9/16", "169.254.88.11"}, {"192.168.45.2/24", "192.168.45.3"}} {
		t.Run(test.address, func(t *testing.T) {
			h := testHost()
			h.binding = fixture(true, true, test.address)
			p, status := h.reserve(test.client, h.code)
			if status != 200 {
				t.Fatal("pairing failed")
			}
			defer h.remove(p)
			// Exercise both mapped and native IPv4 representations.
			socket := &bridgeSocket{addr: &net.UDPAddr{IP: h.binding.lan.IP, Port: 50003}, in: make(chan []byte, 64), done: make(chan struct{})}
			client := &bridgeSocket{addr: &net.UDPAddr{IP: net.ParseIP(test.client).To4(), Port: 50004}, in: make(chan []byte, 64), done: make(chan struct{})}
			socket.other, client.other = client, socket
			mux := ice.NewUDPMuxDefault(ice.UDPMuxParams{UDPConn: client})
			defer mux.Close()
			var settings webrtc.SettingEngine
			settings.SetICEMulticastDNSMode(ice.MulticastDNSModeDisabled)
			settings.SetICEUDPMux(mux)
			settings.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
			pc, err := webrtc.NewAPI(webrtc.WithSettingEngine(settings)).NewPeerConnection(webrtc.Configuration{})
			if err != nil {
				t.Fatal(err)
			}
			defer pc.Close()
			got := make(chan bool, 1)
			pc.OnTrack(func(track *webrtc.TrackRemote, _ *webrtc.RTPReceiver) {
				packet, _, err := track.ReadRTP()
				got <- err == nil && packet.Payload[0] == 0x65 && track.Codec().MimeType == webrtc.MimeTypeH264
			})
			_, err = pc.AddTransceiverFromKind(webrtc.RTPCodecTypeVideo, webrtc.RTPTransceiverInit{Direction: webrtc.RTPTransceiverDirectionRecvonly})
			if err != nil {
				t.Fatal(err)
			}
			offer, err := pc.CreateOffer(nil)
			if err != nil {
				t.Fatal(err)
			}
			if err = pc.SetLocalDescription(offer); err != nil {
				t.Fatal(err)
			}
			sdp, err := p.answer(h, offer.SDP, func() (net.PacketConn, error) { return socket, nil })
			if err != nil {
				t.Fatal(err)
			}
			if !strings.Contains(sdp, h.binding.lan.IP.String()+" 50003 typ host") ||
				onlyHostCandidates(sdp+"\na=candidate:xyz 1 udp 44 192.168.72.40 50004 typ host\n", h.binding.lan.IP) {
				t.Fatal("wrong ICE binding")
			}
			if err = pc.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeAnswer, SDP: sdp}); err != nil {
				t.Fatal(err)
			}
			deadline := time.After(4 * time.Second)
			tick := time.NewTicker(time.Second / 60)
			defer tick.Stop()
			for {
				select {
				case <-tick.C:
					if p.connected.Load() {
						// Minimal test NAL for RTP routing. Decoding is tested in Chrome.
						p.send([]byte{0, 0, 0, 1, 0x65, 1, 2, 3}, time.Second/60)
					}
				case ok := <-got:
					if !ok {
						t.Fatal("invalid media")
					}
					h.server = &http.Server{}
					h.checkPath(network{})
					select {
					case <-socket.done:
					default:
						t.Fatal("media socket still open")
					}
					return
				case <-deadline:
					t.Fatal("ICE, DTLS or video transport failed", pc.ConnectionState())
				}
			}
		})
	}
}

func boundIndex(t *testing.T, conn syscall.Conn) int {
	t.Helper()
	raw, err := conn.SyscallConn()
	if err != nil {
		t.Fatal(err)
	}
	var index int
	if e := raw.Control(func(fd uintptr) { index, err = unix.GetsockoptInt(int(fd), unix.IPPROTO_IP, unix.IP_BOUND_IF) }); e != nil {
		t.Fatal(e)
	}
	if err != nil {
		t.Fatal(err)
	}
	return index
}

func TestMacSocketAndSwitch(t *testing.T) {
	n := scanNetwork()
	t.Logf("Wi-Fi %s %s, Thunderbolt %s %s", n.wifi.name, n.wifi.state, n.thunderbolt.name, n.thunderbolt.state)
	if !n.wifi.ready() {
		t.Skip("no active Wi-Fi interface")
	}
	p := n.wifi
	// Restrict even the test listener to this Mac.
	p.lan.Mask = net.CIDRMask(32, 32)
	tcp, err := p.tcp(0)
	if err != nil {
		t.Fatal(err)
	}
	defer tcp.Close()
	udp, err := p.udp()
	if err != nil {
		t.Fatal(err)
	}
	defer udp.Close()
	for _, c := range []syscall.Conn{tcp.(syscall.Conn), udp.(syscall.Conn)} {
		if boundIndex(t, c) != p.index {
			t.Fatal("socket not pinned to selected path")
		}
	}
	if !udp.LocalAddr().(*net.UDPAddr).IP.Equal(p.lan.IP) || !tcp.Addr().(*net.TCPAddr).IP.Equal(p.lan.IP) {
		t.Fatal("wrong addresses")
	}
	if err = selectHost(p, false, 0); err != nil {
		t.Fatal(err)
	}
	defer OAStop()
	old := active
	peer, _ := old.reserve(p.lan.IP.String(), old.code)
	oldCode := old.code
	// Simulate the selection transaction on the same isolated adapter,
	// including an unavailable port. Does not change real network settings.
	target := p
	target.wired = true
	if selectHost(target, false, 0) == nil || selectHost(path{}, true, 0) == nil ||
		selectHost(target, true, tcp.Addr().(*net.TCPAddr).Port) == nil ||
		active != old || old.closed || old.code != oldCode || peer.closed {
		t.Fatal("switch rollback failed")
	}
	if err = selectHost(target, true, 0); err != nil {
		t.Fatal(err)
	}
	if active == old || !old.closed || !peer.closed || active.code == oldCode || !active.binding.wired {
		t.Fatal("switch failed")
	}
	if _, status := active.reserve(p.lan.IP.String(), oldCode); status != 403 {
		t.Fatal("accepted old code")
	}
	wired := active
	if err = selectHost(p, true, 0); err != nil || !wired.closed || active.binding.wired {
		t.Fatal("switch back failed")
	}
}
