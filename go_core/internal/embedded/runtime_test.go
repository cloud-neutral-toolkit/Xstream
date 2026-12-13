package embedded

import (
	"fmt"
	"net"
	"testing"
)

func TestStartFailureReleasesListenersAndAllowsRetry(t *testing.T) {
	reserve := func() net.Listener {
		listener, err := net.Listen("tcp4", "127.0.0.1:0")
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { listener.Close() })
		return listener
	}
	first, blocked := reserve(), reserve()
	config := []byte(fmt.Sprintf(`{"inbounds":[
		{"listen":"127.0.0.1","port":%d,"protocol":"socks","tag":"first"},
		{"listen":"127.0.0.1","port":%d,"protocol":"socks","tag":"second"}],
		"outbounds":[{"protocol":"freedom"}]}`,
		first.Addr().(*net.TCPAddr).Port, blocked.Addr().(*net.TCPAddr).Port))
	first.Close()
	t.Cleanup(func() { StopXray() })
	if err := RunXrayFromJSON(config); err == nil || GetXrayState() {
		t.Fatal("expected startup failure on occupied port")
	}
	blocked.Close()
	if err := RunXrayFromJSON(config); err != nil {
		t.Fatal(err)
	}
	if err := RunXrayFromJSON(config); err == nil || !GetXrayState() {
		t.Fatal("duplicate start must preserve the running instance")
	}
	for range 2 {
		if err := StopXray(); err != nil || GetXrayState() {
			t.Fatalf("stop failed: %v", err)
		}
	}
}
