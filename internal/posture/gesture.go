package posture

import "time"

type Hand int

const (
	NoHand Hand = iota
	OtherHand
	OK
)

type gesture struct {
	since   time.Time
	held    int
	waiting bool
	blocked bool
	target  View
}

func (g *gesture) reset() {
	*g = gesture{blocked: g.blocked || g.waiting}
}

// 举手会改变肩部位置，必须等手离开画面再开始采样。
func (t *Tracker) handleGesture(now time.Time, hand Hand, view View) bool {
	g := &t.gesture
	if g.blocked {
		if hand == NoHand {
			g.blocked = false
		}
		return false
	}
	if g.waiting {
		if hand != NoHand {
			return true
		}
		g.waiting = false
		t.Calibrate()
		t.view = view
		t.gesture.target = view
		return false
	}
	if hand != OK || t.collecting {
		g.held = 0
		return false
	}
	if g.held == 0 {
		g.since = now
	}
	g.held++
	if g.held >= 4 && now.Sub(g.since) >= 800*time.Millisecond {
		g.waiting = true
		t.state = Absent
		t.count = 0
	}
	return g.waiting
}
