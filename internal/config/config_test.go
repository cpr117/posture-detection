package config

import "testing"

func TestRejectUnsafeIntervals(t *testing.T) {
	for _, s := range []string{"camera: {fps: 0}", "notification: {delay: -1}", "notification: {interval: 0}", "notification: {delay: 1.5}", "notification: {intervl: 3}"} {
		if _, err := Parse([]byte(s)); err == nil {
			t.Errorf("应拒绝 %s", s)
		}
	}
	cfg, err := Parse([]byte("notification: {enable: false, interval: 90}"))
	if err != nil || cfg.Notification.Enable || cfg.Notification.Interval != 90 || cfg.Notification.Delay != 15 {
		t.Fatalf("%+v %v", cfg, err)
	}
}
