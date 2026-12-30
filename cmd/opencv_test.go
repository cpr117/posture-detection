//go:build opencv && matprofile

package main

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"gocv.io/x/gocv"
	"posture-detector/internal/config"
	"posture-detector/internal/detector"
	"posture-detector/internal/posture"
)

func TestStreamReleasesFramesOnDisconnect(t *testing.T) {
	cwd, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(".."); err != nil {
		t.Fatal(err)
	}
	defer os.Chdir(cwd)
	cfg := config.GetConfig()
	d, err := detector.NewPoseDetector()
	if err != nil {
		t.Fatal(err)
	}
	defer d.Close()
	m := posture.New(15*time.Second, 30*time.Second)
	disconnected := errors.New("测试断流")
	for round := 0; round < 2; round++ {
		frames := 0
		read := func() (gocv.Mat, error) {
			if frames == 90 {
				return gocv.Mat{}, disconnected
			}
			frames++
			return gocv.NewMatWithSize(480, 640, gocv.MatTypeCV8UC3), nil
		}
		err = process(context.Background(), read, d, m, cfg)
		if !errors.Is(err, disconnected) {
			t.Fatalf("应将断流报告给重连循环，实际为 %v", err)
		}
		if n := gocv.MatProfile.Count(); n != 0 {
			t.Fatalf("第 %d 段视频有 %d 个图像对象未释放", round+1, n)
		}
	}
}
