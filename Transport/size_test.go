package main

import (
	"fmt"
	"math"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestSizes(t *testing.T) {
	for _, pair := range []struct {
		in  measurement
		out mode
	}{
		{measurement{2560, 1664, 2}, mode{2560, 1664, 2}},
		{measurement{3024, 1964, 2}, mode{3024, 1964, 2}},
		{measurement{1920, 1080, 1.25}, mode{1920, 1080, 1}},
		{measurement{1366, 768, 1}, mode{1366, 768, 1}},
		{measurement{5120, 2880, 2}, mode{3840, 2160, 2}},
		{measurement{3840, 2160, 2}, mode{3840, 2160, 2}},
	} {
		if got := pair.in.fit(fullBudget); got != pair.out {
			t.Fatal(pair, got)
		}
	}
	for _, bad := range []measurement{{0, 0, 1}, {-1, 1000, 1}, {90000, 50000, 1}, {9000, 400, 1}, {2048, 1440, 99}} {
		if bad.valid() {
			t.Fatal(bad)
		}
	}
	for w := 321; w < 32768; w += 237 {
		for h := 320; h < 32768; h += 201 {
			m := measurement{w, h, 2}
			if !m.valid() {
				continue
			}
			for _, budget := range []int{fullBudget, reducedBudget} {
				s := m.fit(budget)
				if s.Width > min(w, 3840) || s.Height > min(h, 3840) || s.Width*s.Height > budget ||
					s.Width%2 != 0 || s.Height%2 != 0 || math.Abs(float64(w*s.Height)/float64(h*s.Width)-1) > .005 {
					t.Fatal(m, s, budget)
				}
			}
		}
	}
}

func TestResizeAuthorization(t *testing.T) {
	h := testHost()
	one, _ := h.reserve("192.168.5.2", h.code)
	two, _ := h.reserve("192.168.5.3", h.code)
	request := func(token, ip string, seq, width int) int {
		body := fmt.Sprintf(`{"token":%q,"sequence":%d,"screen":{"width":%d,"height":1600,"dpr":2}}`, token, seq, width)
		r := httptest.NewRequest("POST", "/size", strings.NewReader(body))
		r.Host = h.address
		r.RemoteAddr = ip + ":56299"
		r.Header.Set("Content-Type", "application/json")
		r.Header.Set("Origin", "http://"+h.address)
		w := httptest.NewRecorder()
		h.ServeHTTP(w, r)
		return w.Code
	}
	if request("", one.ip, 1, 2560) != 410 || request(two.token, one.ip, 1, 2560) != 410 ||
		request(one.token, one.ip, 1, 50000) != 400 || request(one.token, one.ip, 1, 2560) != 200 ||
		request(one.token, one.ip, 2, 2880) != 429 || request(one.token, one.ip, 1, 2880) != 400 ||
		one.size.Width != 2560 || two.size.Width != 0 {
		t.Fatal("resize guards failed")
	}
	one.changed = time.Time{}
	if one.resize(measurement{2560, 1600, 2}, 3, true) != 200 || one.size.Width*one.size.Height > reducedBudget {
		t.Fatal("downscale failed")
	}
	h.remove(one)
	if request(one.token, one.ip, 4, 3000) != 410 {
		t.Fatal("stale session")
	}
}
