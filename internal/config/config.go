package config

import (
	"fmt"
	"log"
	"os"

	"gopkg.in/yaml.v2"
)

type Config struct {
	Detector struct {
		ScaleFactor              float64 `yaml:"scale_factor"`
		MinNeighbors             int     `yaml:"min_neighbors"`
		MinFaceSize              int     `yaml:"min_face_size"`
		MaxFaceSize              int     `yaml:"max_face_size"`
		EnableSideView           bool    `yaml:"enable_side_view"`
		EnableHunchbackDetection bool    `yaml:"enable_hunchback_detection"`
		HunchbackAngleThreshold  float64 `yaml:"hunchback_angle_threshold"`
		MinSitDistance           int     `yaml:"min_sit_distance"`
		MaxSitDistance           int     `yaml:"max_sit_distance"`
		MinSitHeight             int     `yaml:"min_sit_height"`
		MaxSitHeight             int     `yaml:"max_sit_height"`
	} `yaml:"detector"`
	Camera struct {
		Width        int  `yaml:"width"`
		Height       int  `yaml:"height"`
		FPS          int  `yaml:"fps"`
		Autofocus    bool `yaml:"autofocus"`
		Autoexposure bool `yaml:"autoexposure"`
		Brightness   int  `yaml:"brightness"`
		Contrast     int  `yaml:"contrast"`
	} `yaml:"camera"`
	Display struct {
		ShowWindow   bool   `yaml:"show_window"`
		WindowWidth  int    `yaml:"window_width"`
		WindowHeight int    `yaml:"window_height"`
		WindowTitle  string `yaml:"window_title"`
	} `yaml:"display"`
	Notification struct {
		Enable   bool    `yaml:"enable"`
		Interval Seconds `yaml:"interval"`
		Delay    Seconds `yaml:"delay"`
	} `yaml:"notification"`
}

type Seconds int

func (s *Seconds) UnmarshalYAML(decode func(interface{}) error) error {
	var v interface{}
	if err := decode(&v); err != nil {
		return err
	}
	n, ok := v.(int)
	if !ok || n <= 0 || n > 86400 {
		return fmt.Errorf("提醒时间须为 1 到 86400 之间的整数秒")
	}
	*s = Seconds(n)
	return nil
}

func Parse(data []byte) (*Config, error) {
	c := &Config{}
	c.Camera.FPS = 30
	c.Notification.Enable = true
	c.Notification.Delay = 15
	c.Notification.Interval = 30
	if err := yaml.UnmarshalStrict(data, c); err != nil {
		return nil, err
	}
	if c.Camera.FPS < 1 || c.Camera.FPS > 120 {
		return nil, fmt.Errorf("摄像头帧率须为 1 到 120")
	}
	return c, nil
}

func Read(path string) (*Config, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	return Parse(data)
}

var config *Config

func GetConfig() *Config {
	if config == nil {
		c, err := Read("config/config.yaml")
		if err != nil {
			log.Fatal(err)
		}
		config = c
	}
	return config
}
