//go:build opencv || !darwin

package main

import (
	"context"
	"log"
	"os"
	"os/signal"
	"runtime"
	"syscall"
	"time"

	"gocv.io/x/gocv"

	"posture-detector/internal/camera"
	"posture-detector/internal/config"
	"posture-detector/internal/detector"
	"posture-detector/internal/posture"
)

func main() {
	runtime.LockOSThread()
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	cfg := config.GetConfig()
	d, err := detector.NewPoseDetector()
	if err != nil {
		log.Fatal(err)
	}
	defer d.Close()
	monitor := posture.New(time.Duration(cfg.Notification.Delay)*time.Second, time.Duration(cfg.Notification.Interval)*time.Second)
	for ctx.Err() == nil {
		cam, err := camera.NewCamera()
		if err == nil {
			err = process(ctx, cam.ReadFrame, d, monitor, cfg)
			cam.Close()
			monitor.Reset()
		}
		if err != nil {
			log.Printf("相机不可用，2 秒后重连。%v", err)
			select {
			case <-ctx.Done():
				return
			case <-time.After(2 * time.Second):
			}
		}
	}
}

func process(ctx context.Context, read func() (gocv.Mat, error), d *detector.PoseDetector, monitor *posture.Monitor, cfg *config.Config) error {
	tick := time.NewTicker(time.Second / time.Duration(cfg.Camera.FPS))
	defer tick.Stop()
	var last posture.State = -1
	for {
		select {
		case <-ctx.Done():
			return nil
		case <-tick.C:
		}
		frame, err := read()
		if err != nil {
			return err
		}
		result, err := d.DetectPose(frame)
		frame.Close()
		if err != nil {
			return err
		}
		observation := monitor.Observe(time.Now(), result.Face)
		if observation.State != last {
			last = observation.State
			if !result.HasPerson {
				log.Print("未检测到人脸，暂停提醒")
			} else {
				log.Printf("检测到人脸，%s，%s", result.FacePosition, result.SitDistance)
			}
		}
		if observation.Alert && cfg.Notification.Enable {
			if observation.State == posture.TooClose {
				log.Print("提醒，请与屏幕保持距离")
			} else {
				log.Print("提醒，请抬头坐直")
			}
		}
	}
}
