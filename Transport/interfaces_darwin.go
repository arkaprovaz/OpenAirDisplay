package main

/*
#cgo LDFLAGS: -framework CoreFoundation -framework SystemConfiguration
#include <CoreFoundation/CoreFoundation.h>
#include <SystemConfiguration/SystemConfiguration.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/sockio.h>
#include <net/if.h>
#include <net/if_media.h>
#include <unistd.h>
#include <string.h>

typedef struct {
    char name[IFNAMSIZ];
    int active;
} OALink;

static void inventory(OALink *wifi, OALink *thunderbolt) {
    CFArrayRef list = SCNetworkInterfaceCopyAll();
    if (!list) return;
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    for (CFIndex i = 0; i < CFArrayGetCount(list); i++) {
        SCNetworkInterfaceRef item = CFArrayGetValueAtIndex(list,i);
        CFStringRef name = SCNetworkInterfaceGetBSDName(item);
        CFStringRef type = SCNetworkInterfaceGetInterfaceType(item);
        if (!name || !type) continue;
        OALink *out = NULL;
        if (CFEqual(type, kSCNetworkInterfaceTypeIEEE80211) && CFStringHasPrefix(name,CFSTR("en"))) {
            out = wifi;
        } else if (CFEqual(type,CFSTR("Bridge")) && CFStringHasPrefix(name,CFSTR("bridge"))) {
            // This is the hardware label, not the user-editable service name.
            CFStringRef hardware = SCNetworkInterfaceGetLocalizedDisplayName(item);
            if (hardware && CFStringFind(hardware,CFSTR("Thunderbolt"),kCFCompareCaseInsensitive).location != kCFNotFound)
                out = thunderbolt;
        }
        if (!out || out->name[0]) continue;
        if (!CFStringGetCString(name,out->name,IFNAMSIZ,kCFStringEncodingASCII)) continue;
        // IFF_RUNNING is set even on an unplugged bridge. Check media carrier.
        struct ifmediareq media = {0};
        strlcpy(media.ifm_name,out->name,sizeof media.ifm_name);
        int mask = IFM_AVALID | IFM_ACTIVE;
        out->active = fd >= 0 && ioctl(fd,SIOCGIFMEDIA,&media)==0 &&
            (media.ifm_status & mask)==mask;
    }
    if (fd >= 0) close(fd);
    CFRelease(list);
}
*/
import "C"

import (
	"net"
	"syscall"

	"golang.org/x/sys/unix"
)

func scanNetwork() network {
	var wireless, cable C.OALink
	C.inventory(&wireless, &cable)
	read := func(link *C.OALink, wired bool) path {
		name := C.GoString(&link.name[0])
		iface, err := net.InterfaceByName(name)
		if err != nil {
			return path{state: "missing", wired: wired}
		}
		addresses, _ := iface.Addrs()
		return selectPath(*iface, link.active != 0, wired, addresses)
	}
	return combine(read(&wireless, false), read(&cable, true))
}

// Bind before TCP listen or UDP ICE gathering, including when two networks
// have competing routes. A failed bind is never retried on a wildcard.
func (p path) config() net.ListenConfig {
	return net.ListenConfig{Control: func(_, _ string, raw syscall.RawConn) error {
		var err error
		if e := raw.Control(func(fd uintptr) {
			err = unix.SetsockoptInt(int(fd), unix.IPPROTO_IP, unix.IP_BOUND_IF, p.index)
		}); e != nil {
			return e
		}
		return err
	}}
}
