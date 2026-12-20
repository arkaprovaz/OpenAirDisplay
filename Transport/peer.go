package main

import (
	"errors"
	"net"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/pion/ice/v4"
	"github.com/pion/rtcp"
	"github.com/pion/rtp"
	"github.com/pion/rtp/codecs"
	"github.com/pion/webrtc/v4"
)

// Each authorized browser gets its own socket. Only its HTTP source IP
// can exchange ICE, DTLS and media packets with this connection.
type clientSocket struct {
	net.PacketConn
	ip net.IP
}

func (s clientSocket) LocalAddr() net.Addr {
	// A mapped 16-byte IPv4 address can be classified as IPv6 link-local
	// and suppressed by ICE. Our sockets are exclusively udp4.
	addr := *s.PacketConn.LocalAddr().(*net.UDPAddr)
	addr.IP = addr.IP.To4()
	return &addr
}

func (s clientSocket) ReadFrom(buf []byte) (int, net.Addr, error) {
	for {
		n, addr, err := s.PacketConn.ReadFrom(buf)
		if err != nil || addr.(*net.UDPAddr).IP.Equal(s.ip) {
			return n, addr, err
		}
	}
}

func (s clientSocket) WriteTo(buf []byte, a net.Addr) (int, error) {
	if !a.(*net.UDPAddr).IP.Equal(s.ip) {
		return 0, errors.New("wrong peer")
	}
	return s.PacketConn.WriteTo(buf, a)
}

type peer struct {
	request          measurement
	size             mode
	sequence         uint64
	reduced          bool
	changed          time.Time
	id               uint64
	slot             int
	ip, token, kind  string
	packetsMu        sync.Mutex
	packetizer       rtp.Packetizer
	mu               sync.Mutex
	closed           bool
	mux              ice.UDPMux
	pc               *webrtc.PeerConnection
	track            *webrtc.TrackLocalStaticRTP
	connected, force atomic.Bool
	sent             atomic.Uint64
}

func (p *peer) close() {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.closed {
		return
	}
	p.closed = true
	p.connected.Store(false)
	if p.pc != nil {
		p.pc.Close()
	}
	if p.mux != nil {
		p.mux.Close()
	}
}

func (p *peer) connect(h *host, offer string) (string, error) {
	return p.answer(h, offer, h.binding.udp)
}

func (p *peer) answer(h *host, offer string, open func() (net.PacketConn, error)) (string, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	// The browser sends its offer before ICE gathering. Let it initiate
	// checks against our LAN candidate. No remote addresses in signaling.
	if p.closed || strings.Count(offer, "\nm=") != 1 || !strings.Contains(offer, "\nm=video ") ||
		!strings.Contains(offer, "a=recvonly") || strings.Contains(offer, "a=candidate:") {
		return "", errors.New("expected a receive-only video offer")
	}
	socket, err := open()
	if err != nil {
		return "", err
	}
	remote := net.ParseIP(p.ip)
	p.mux = ice.NewUDPMuxDefault(ice.UDPMuxParams{UDPConn: clientSocket{socket, remote}})
	var settings webrtc.SettingEngine
	settings.SetLite(true)
	settings.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	settings.SetICEMulticastDNSMode(ice.MulticastDNSModeDisabled)
	settings.SetICEUDPMux(p.mux)
	settings.SetIPFilter(h.binding.lan.IP.Equal)
	settings.SetInterfaceFilter(func(name string) bool { return name == h.binding.name })
	settings.SetRemoteIPFilter(remote.Equal)

	settings.SetICETimeouts(6*time.Second, 12*time.Second, 2*time.Second)
	api := webrtc.NewAPI(webrtc.WithSettingEngine(settings))
	pc, err := api.NewPeerConnection(webrtc.Configuration{})
	if err != nil {
		return "", err
	}
	p.pc = pc
	track, err := webrtc.NewTrackLocalStaticRTP(webrtc.RTPCodecCapability{
		MimeType: webrtc.MimeTypeH264, ClockRate: 90000,
		SDPFmtpLine: "level-asymmetry-allowed=1;packetization-mode=1;profile-level-id=42e01f",
	}, "screen", "openair")
	if err != nil {
		return "", err
	}
	p.track = track
	p.packetizer = rtp.NewPacketizerWithOptions(1200, &codecs.H264Payloader{}, rtp.NewRandomSequencer(), 90000)
	sender, err := pc.AddTrack(track)
	if err != nil {
		return "", err
	}
	go func() {
		for {
			packets, _, err := sender.ReadRTCP()
			if err != nil {
				return
			}
			for _, pkt := range packets {
				switch pkt.(type) {
				case *rtcp.PictureLossIndication, *rtcp.FullIntraRequest:
					p.force.Store(true)
				}
			}
		}
	}()
	pc.OnConnectionStateChange(func(state webrtc.PeerConnectionState) {
		switch state {
		case webrtc.PeerConnectionStateConnected:
			p.force.Store(true)
			p.connected.Store(true)
		case webrtc.PeerConnectionStateFailed, webrtc.PeerConnectionStateClosed, webrtc.PeerConnectionStateDisconnected:
			go h.remove(p)
		}
	})
	if err = pc.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeOffer, SDP: offer}); err != nil {
		return "", err
	}
	answer, err := pc.CreateAnswer(nil)
	if err != nil {
		return "", err
	}
	done := webrtc.GatheringCompletePromise(pc)
	if err = pc.SetLocalDescription(answer); err != nil {
		return "", err
	}
	select {
	case <-done:
	case <-time.After(3 * time.Second):
		return "", errors.New("ICE timeout")
	}
	sdp := pc.LocalDescription().SDP
	if !onlyHostCandidates(sdp, h.binding.lan.IP) || !strings.Contains(sdp, "a=sendonly") ||
		!strings.Contains(strings.ToLower(sdp), "h264/90000") {
		return "", errors.New("no H.264 candidate")
	}
	time.AfterFunc(15*time.Second, func() {
		if !p.connected.Load() {
			h.remove(p)
		}
	})
	return sdp, nil
}

// VideoToolbox delivers frames in order from one encoder per peer.
// Advance the RTP clock before packetizing. A static desktop can pause
// for half a second and the next frame must carry that gap immediately.
func (p *peer) send(data []byte, duration time.Duration) {
	if !p.connected.Load() {
		return
	}
	p.packetsMu.Lock()
	defer p.packetsMu.Unlock()
	p.packetizer.SkipSamples(uint32(duration.Seconds()*90000 + 0.5))
	packets := p.packetizer.Packetize(data, 0)
	if len(packets) == 0 {
		return
	}
	for _, packet := range packets {
		if err := p.track.WriteRTP(packet); err != nil {
			p.force.Store(true)
			return
		}
	}
	p.sent.Add(1)
}

// Refuse to send a browser any fallback route, even if ICE defaults change.
func onlyHostCandidates(sdp string, local net.IP) bool {
	found := false
	for _, line := range strings.Split(sdp, "\n") {
		if !strings.HasPrefix(line, "a=candidate:") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) < 8 || !strings.EqualFold(fields[2], "udp") ||
			!local.Equal(net.ParseIP(fields[4])) || fields[6] != "typ" || fields[7] != "host" {
			return false
		}
		found = true
	}
	return found
}
