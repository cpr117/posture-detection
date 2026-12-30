# macOS 应用负责图像识别，Go 负责坐姿判断

相机授权需要稳定的应用身份，坐姿判断则需要在没有相机的环境中反复验证。macOS 默认启动应用包，由 Swift 使用 AVFoundation 采集画面、Vision 识别人脸、人体和手势，再把观测值传给同一进程内的 Go 判断逻辑。Go 负责识别机位、校准、判断坐姿和触发提醒，Swift 负责展示结果。

## 影响

应用无需安装 OpenCV，测试也能直接用模拟观测值和时间验证判断规则。代价是两端必须约定字段、单位和状态编号，修改时需同步检查 [Swift 识别结果](../../mac/Services/PoseDetector.swift)、[Go 桥接层](../../mac/Bridge/main.go)和 [Swift 状态映射](../../mac/App/Monitor.swift)。

[OpenCV 实验入口](../../cmd/opencv.go)仍按人脸位置和大小判断坐姿。它与 macOS 应用的判断依据不同，不能用它验证侧面机位或手势校准。
