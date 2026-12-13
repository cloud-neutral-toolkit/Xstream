package embedded

import (
	"bytes"
	"errors"
	"runtime/debug"
	"sync"

	"github.com/xtls/libxray/memory"
	"github.com/xtls/xray-core/core"
	_ "github.com/xtls/xray-core/main/distro/all"
)

var (
	mu     sync.Mutex
	server *core.Instance
)

func RunXrayFromJSON(data []byte) error {
	mu.Lock()
	defer mu.Unlock()
	if server != nil {
		return errors.New("already running")
	}
	memory.InitForceFree()
	config, err := core.LoadConfig("json", bytes.NewReader(data))
	if err != nil {
		return err
	}
	instance, err := core.New(config)
	if err != nil {
		return err
	}
	if err := instance.Start(); err != nil {
		return errors.Join(err, instance.Close())
	}
	server = instance
	debug.FreeOSMemory()
	return nil
}

func GetXrayState() bool {
	mu.Lock()
	defer mu.Unlock()
	return server != nil && server.IsRunning()
}

func StopXray() error {
	mu.Lock()
	defer mu.Unlock()
	if server == nil {
		return nil
	}
	err := server.Close()
	server = nil
	return err
}
