package main

/*
#include <stdint.h>
#include <stdlib.h>
*/
import "C"

import (
	"encoding/json"
	"errors"
	"sync"
	"time"
	"unsafe"
)

var control sync.Mutex
var active *host

//export OAPaths
func OAPaths() *C.char {
	n := paths()
	b, _ := json.Marshal(map[string]string{"wifi": n.wifi.state, "thunderbolt": n.thunderbolt.state})
	return C.CString(string(b))
}

func selectHost(p path, confirmed bool, port int) error {
	control.Lock()
	defer control.Unlock()
	old := active
	if !p.ready() {
		return errors.New("This connection isn’t ready. Check the cable or Wi-Fi and try again.")
	}
	if old != nil && !confirmed {
		return errors.New("Confirm the switch before disconnecting displays.")
	}
	if old != nil && old.binding.matches(p) {
		return nil
	}
	h, err := start(p, port)
	if err != nil {
		return errors.New("Can’t open this connection. Check local network access and close other hosts using port 8787.")
	}
	if old != nil {
		old.mu.Lock()
		previous := old.code
		old.mu.Unlock()
		h.mu.Lock()
		if h.code == previous {
			h.rotate()
		}
		h.mu.Unlock()
	}
	active = h
	if old != nil {
		old.stop()
	}
	return nil
}

//export OASelect
func OASelect(wired, confirmed C.int) *C.char {
	paths()
	n := scanNetwork()
	latest.Store(&n)
	if err := selectHost(n.selected(wired != 0), confirmed != 0, 8787); err != nil {
		return C.CString(err.Error())
	}
	return nil
}

//export OAStatus
func OAStatus() *C.char {
	control.Lock()
	defer control.Unlock()
	if active == nil {
		return nil
	}
	b, _ := json.Marshal(active.snapshot())
	return C.CString(string(b))
}

//export OAStop
func OAStop() {
	control.Lock()
	h := active
	active = nil
	control.Unlock()
	if h != nil {
		h.stop()
	}
}

// Protected by control, including host creation and link switches.
var approvalSetting bool

//export OARequireApproval
func OARequireApproval(enabled C.int) {
	control.Lock()
	defer control.Unlock()
	approvalSetting = enabled != 0
	if active != nil {
		active.setApproval(approvalSetting)
	}
}

//export OADecide
func OADecide(id C.uint64_t, allow C.int) {
	control.Lock()
	defer control.Unlock()
	if active != nil {
		active.decide(uint64(id), allow == 1)
	}
}

//export OARotate
func OARotate() {
	control.Lock()
	defer control.Unlock()
	if active != nil {
		active.mu.Lock()
		if active.pendingLocked(time.Now()) == nil {
			active.rotate()
		}
		active.mu.Unlock()
	}
}

// Match the complete lifetime ID, never a reusable display number.
func lookup(id uint64) (*host, *peer) {
	control.Lock()
	defer control.Unlock()
	if active != nil {
		active.mu.Lock()
		defer active.mu.Unlock()
		for _, p := range active.slots {
			if p != nil && p.id == id {
				return active, p
			}
		}
	}
	return nil, nil
}

//export OADrop
func OADrop(id C.uint64_t) {
	h, p := lookup(uint64(id))
	if p != nil {
		h.remove(p)
	}
}

//export OANeedsKey
func OANeedsKey(id C.uint64_t) C.int {
	_, p := lookup(uint64(id))
	if p != nil && p.force.Swap(false) {
		return 1
	}
	return 0
}

//export OAFrame
func OAFrame(id C.uint64_t, buf unsafe.Pointer, size C.int, seconds C.double) {
	_, p := lookup(uint64(id))
	if p != nil && size > 0 {
		p.send(C.GoBytes(buf, size), time.Duration(float64(time.Second)*float64(seconds)))
	}
}

func main() {}

//export OAReduce
func OAReduce(id C.uint64_t) C.int {
	h, p := lookup(uint64(id))
	if p == nil {
		return 0
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.slots[p.slot] != p || p.reduced {
		return 0
	}
	small := p.request.fit(reducedBudget)
	if small == p.size {
		return 0
	}
	p.size = small
	p.reduced = true
	p.force.Store(true)
	return 1
}
