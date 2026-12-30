package posture

import (
	"testing"
	"time"
)

func TestOKWaitsForReleaseBeforeSampling(t *testing.T) {
	m := NewTracker(15*time.Second, 30*time.Second)
	f := Frame{Frontal: true, Face: Face{Width: 0.25, Y: 0.5}, Pitch: 28, Hand: OK}
	start := time.Unix(100, 0)
	for i := 0; i <= 40; i++ {
		if i == 20 {
			f.Hand = NoHand
			f.Pitch = 4
		}
		r := m.Track(start.Add(time.Duration(i)*200*time.Millisecond), f)
		if i >= 4 && i < 20 && r.State != ReleaseHand {
			t.Fatalf("举手中第 %d 帧 %+v", i, r)
		}
		if r.Saved != (i == 35) || r.Alert {
			t.Fatalf("第 %d 帧 %+v", i, r)
		}
	}
	if m.Standard.Front.Head != 4 {
		t.Fatal(m.Standard)
	}
}

func TestOKInterruptedOrCancelled(t *testing.T) {
	m := NewTracker(15*time.Second, 30*time.Second)
	f := profile()
	f.Hand = OK
	for i := 0; i < 30; i++ {
		x := f
		if i%4 == 3 {
			x.Multiple = true
		}
		if r := m.Track(time.Unix(100, 0).Add(time.Duration(i)*200*time.Millisecond), x); r.State == ReleaseHand || r.Saved {
			t.Fatal(r)
		}
	}
	for i := 0; i < 6; i++ {
		m.Track(time.Unix(106, 0).Add(time.Duration(i)*200*time.Millisecond), f)
	}
	m.Reset()
	for i := 0; i < 20; i++ {
		r := m.Track(time.Unix(108, 0).Add(time.Duration(i)*200*time.Millisecond), f)
		if r.State == ReleaseHand || r.Saved {
			t.Fatal(r)
		}
	}
}

func TestOKCannotCalibrateAnotherView(t *testing.T) {
	m := NewTracker(15*time.Second, 30*time.Second)
	f := profile()
	f.Hand = OK
	for i := 0; i < 6; i++ {
		m.Track(time.Unix(100, 0).Add(time.Duration(i)*200*time.Millisecond), f)
	}
	for i := 0; i < 25; i++ {
		r := m.Track(time.Unix(102, 0).Add(time.Duration(i)*200*time.Millisecond), Frame{Frontal: true, Face: Face{Width: 0.25, Y: 0.5}})
		if r.Saved || r.State == Calibrating {
			t.Fatal(r)
		}
	}
}

func TestHandReturnsDuringCalibration(t *testing.T) {
	m := NewTracker(15*time.Second, 30*time.Second)
	f := profile()
	for i := 0; i <= 32; i++ {
		f.Hand = NoHand
		if i < 6 {
			f.Hand = OK
		}
		if i == 16 {
			f.Hand = OtherHand
		}
		r := m.Track(time.Unix(100, 0).Add(time.Duration(i)*200*time.Millisecond), f)
		if i == 16 && r.State != ReleaseHand || r.Saved != (i == 32) {
			t.Fatal(i, r)
		}
	}
}
