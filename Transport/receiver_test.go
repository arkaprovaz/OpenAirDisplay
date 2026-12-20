package main

import "testing"

func TestNumericReceiverRoutes(t *testing.T) {
	n := combine(fixture(false, true, "192.168.72.40/24"), fixture(true, true, "169.254.32.12/16"))
	for _, addr := range []string{"192.168.72.41", "192.168.72.41:8787", "http://192.168.72.41:8787/", " 192.168.72.41 "} {
		d, ok := destinationFor(addr, n, false)
		if !ok || d.origin != "http://192.168.72.41:8787" || d.binding.wired {
			t.Fatal(addr)
		}
	}
	for _, addr := range []string{"192.168.72.40", "192.168.72.41:8080", "192.168.72.0", "192.168.72.255", "10.0.0.1", "example.com", "https://192.168.72.41", "http://192.168.72.41/token", "192.168.72.41?test", "192.168.72.41#test", "192.168.72.42@192.168.72.41", "127.0.0.1", "0.0.0.0", "::1", "169.254.0.3", "169.254.255.1", "203.0.113.12", "169.254.32.12"} {
		if _, ok := destinationFor(addr, n, false); ok {
			t.Fatal("accepted", addr)
		}
	}
	if d, ok := destinationFor("169.254.17.129", n, false); !ok || !d.binding.wired {
		t.Fatal("wired")
	}
	n.thunderbolt.state = "unplugged"
	if _, ok := destinationFor("169.254.17.129", n, false); ok {
		t.Fatal("lost route")
	}
}
