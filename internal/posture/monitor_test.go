package posture

import (
	"testing"
	"time"
)

func TestContinuousDeviation(t *testing.T) {
	m := New(15*time.Second, 30*time.Second)
	start := time.Unix(1000, 0)
	near := Face{Width: 0.46, Y: 0.5}
	for sec := 0; sec <= 64; sec++ {
		f := near
		if sec == 10 {
			f = Face{}
		}
		if sec == 18 {
			f = Face{Width: 0.25, Y: 0.5}
		}
		r := m.Observe(start.Add(time.Duration(sec)*time.Second), f)
		if sec == 10 && r.State != Absent {
			t.Errorf("离座时仍在判断坐姿 %+v", r)
		}
		if r.Alert != (sec == 34 || sec == 64) {
			t.Errorf("第 %d 秒的提醒不符合连续计时和冷却规则 %+v", sec, r)
		}
	}
}

func TestDelayChangeDuringDeviation(t *testing.T) {
	monitor := New(15*time.Second, 30*time.Second)
	for second := 0; second <= 35; second++ {
		switch second {
		case 4:
			monitor.SetDelay(5 * time.Second)
		case 6:
			monitor.SetDelay(time.Second)
		}
		result := monitor.Observe(time.Unix(1000+int64(second), 0), Face{Width: 0.46, Y: 0.5})
		if result.Alert != (second == 5 || second == 35) {
			t.Fatalf("第 %d 秒提醒时间错误 %+v", second, result)
		}
	}
}

func TestCalibrationNeedsAnUninterruptedFace(t *testing.T) {
	m := New(15*time.Second, 30*time.Second)
	start := time.Unix(100, 0)
	m.Calibrate()
	for i := 0; i <= 24; i++ {
		f := Face{Width: 0.38, Y: 0.59}
		if i == 7 {
			f = Face{}
		}
		if i == 12 {
			f = Face{Width: 0.7, Y: 0.8}
		}
		r := m.Observe(start.Add(time.Duration(i)*200*time.Millisecond), f)
		if r.Alert || r.Saved != (i == 23) {
			t.Fatalf("第 %d 次采样 %+v", i, r)
		}
	}
	if got := m.Baseline(); got.Width != 0.38 || got.Y != 0.59 {
		t.Fatal(got)
	}
	if got := m.Observe(start.Add(5*time.Second), Face{Width: 0.38, Y: 0.59}); got.State != Normal {
		t.Fatal(got)
	}
	if got := m.Observe(start.Add(6*time.Second), Face{Width: 0.38, Y: 0.72}); got.State != HeadLow {
		t.Fatal(got)
	}
}

func TestLostStreamBreaksContinuity(t *testing.T) {
	m := New(15*time.Second, 30*time.Second)
	for _, sec := range []int64{0, 1, 2, 100, 101} {
		r := m.Observe(time.Unix(sec, 0), Face{Width: 0.30, Y: 0.75})
		if r.Alert || r.Elapsed > 2*time.Second {
			t.Fatal(r)
		}
	}
}

func TestPauseCancelsPartialCalibrationAndTimer(t *testing.T) {
	m := New(15*time.Second, 30*time.Second)
	m.Restore(Face{Width: 0.2, Y: 0.35})
	m.Calibrate()
	m.Observe(time.Unix(1, 0), Face{Width: 0.4, Y: 0.5})
	m.Reset()
	for sec := int64(2); sec <= 17; sec++ {
		r := m.Observe(time.Unix(sec, 0), Face{Width: 0.28, Y: 0.35})
		if r.State != TooClose || r.Alert || r.Saved {
			t.Fatalf("暂停后应保留原标准且重新计时 %d %+v", sec, r)
		}
		if sec == 15 {
			m.Reset()
		}
	}
}

func TestEightHourWorkday(t *testing.T) {
	m := New(15*time.Second, 30*time.Second)
	start := time.Unix(1000, 0)
	var alerts int
	for i := 0; i < 8*3600*5; i++ {
		f := Face{Width: 0.25, Y: 0.44}
		// 每小时先坐直，随后低头 20 秒，再离开 5 分钟。
		second := i / 5 % 3600
		if second >= 3280 && second < 3300 {
			f.Y = 0.68
		}
		if second >= 3300 {
			f = Face{}
		}
		r := m.Observe(start.Add(time.Duration(i)*200*time.Millisecond), f)
		if r.Alert {
			if second != 3295 || r.State != HeadLow {
				t.Fatalf("第 %d 帧误提醒 %+v", i, r)
			}
			alerts++
		}
	}
	if alerts != 8 {
		t.Fatalf("8 段持续低头只应各提醒一次，实际提醒 %d 次", alerts)
	}
}
