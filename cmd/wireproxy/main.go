package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"log"
	"sync"

	"github.com/amnezia-vpn/amneziawg-go/device"
	wireproxyawg "github.com/artem-russkikh/wireproxy-awg"
)

// globalMu protects globalTun from concurrent Start/Stop calls.
var (
	globalMu  sync.Mutex
	globalTun *wireproxyawg.VirtualTun
)

//export StartWireproxy
func StartWireproxy(configPath *C.char) *C.char {
	globalMu.Lock()
	defer globalMu.Unlock()

	if globalTun != nil {
		return C.CString("ERROR: wireproxy is already running, call StopWireproxy first")
	}

	goPath := C.GoString(configPath)

	conf, err := wireproxyawg.ParseConfig(goPath)
	if err != nil {
		return C.CString("ERROR: config parse: " + err.Error())
	}

	logLevel := device.LogLevelVerbose

	tun, err := wireproxyawg.StartWireguard(conf.Device, logLevel)
	if err != nil {
		return C.CString("ERROR: wireguard start: " + err.Error())
	}

	globalTun = tun

	// Spawn all configured routines (SOCKS5, HTTP, TCP tunnels, etc.)
	// in background goroutines so this function returns immediately.
	for _, spawner := range conf.Routines {
		go func(s wireproxyawg.RoutineSpawner) {
			defer func() {
				if r := recover(); r != nil {
					log.Printf("wireproxy routine panic: %v", r)
				}
			}()
			s.SpawnRoutine(tun)
		}(spawner)
	}

	tun.StartPingIPs()

	return C.CString("OK")
}

//export StopWireproxy
func StopWireproxy() *C.char {
	globalMu.Lock()
	defer globalMu.Unlock()

	if globalTun == nil {
		return C.CString("ERROR: wireproxy is not running")
	}

	// Close all tracked listeners (SOCKS5, HTTP, TCP tunnel ports).
	wireproxyawg.CloseAllListeners()

	// Shut down the WireGuard device (closes the tun interface).
	globalTun.Dev.Close()
	globalTun = nil

	return C.CString("OK")
}

// main must stay empty — required by -buildmode=c-shared but never called.
func main() {}
