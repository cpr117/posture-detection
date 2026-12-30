//go:build darwin && !opencv

package main

import (
	"log"
	"os"
	"syscall"
)

func main() {
	// 通过应用包启动，避免相机权限绑定到每次变化的临时 Go 可执行文件。
	const script = "./script/build_and_run.sh"
	if err := syscall.Exec(script, append([]string{script}, os.Args[1:]...), os.Environ()); err != nil {
		log.Fatal(err)
	}
}
