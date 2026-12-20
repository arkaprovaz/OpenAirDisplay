//go:build synthetic

package main

import "C"
import "net"

// The integration test accepts only the Mac's own address.
//
//export OATestStart
func OATestStart() C.int {
	binding := scanNetwork().wifi
	if !binding.ready() {
		return 0
	}
	binding.lan.Mask = net.CIDRMask(32, 32)
	h, err := start(binding, 0)
	if err != nil {
		return 0
	}
	active = h
	return 1
}

func init() { syntheticReceiver = true }
