import Vision

struct Observation {
    var frame = BodyFrame()
    var points: [CGPoint] = []
    var size = CGSize.zero
}

func detectPose(_ handler: VNImageRequestHandler, size: CGSize) throws -> Observation {
    let bodies = VNDetectHumanBodyPoseRequest()
    let faces = VNDetectFaceRectanglesRequest()
    let hands = VNDetectHumanHandPoseRequest()
    try handler.perform([bodies, faces, hands])
    var result = Observation(size: size)
    result.frame.hand = try classifyHands(hands.results ?? [], size: size)
    let people = bodies.results ?? []
    let heads = faces.results ?? []
    guard people.count <= 1, heads.count <= 1 else {
        result.frame.multiple = 1
        return result
    }
    if let face = heads.first {
        result.frame.width = face.boundingBox.width
        result.frame.y = 1 - face.boundingBox.midY
        if let pitch = face.pitch, let yaw = face.yaw, abs(yaw.doubleValue) < 0.60 {
            result.frame.frontal = 1
            result.frame.pitch = pitch.doubleValue * 180 / .pi
        }
    }
    guard let person = people.first else { return result }
    let joints = try person.recognizedPoints(.all)
    func point(_ name: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
        guard let p = joints[name], p.confidence >= 0.45, p.x > 0, p.x < 1, p.y > 0, p.y < 1 else { return nil }
        // 先还原像素比例，避免宽屏上的水平位移被低估。
        return CGPoint(x: p.x * size.width, y: (1-p.y) * size.height)
    }
    func midpoint(_ l: CGPoint?, _ r: CGPoint?) -> CGPoint? {
        guard let l, let r else { return l ?? r }
        return CGPoint(x: (l.x+r.x)/2, y: (l.y+r.y)/2)
    }
    func joint(_ p: CGPoint?) -> PostureJoint {
        guard let p else { return PostureJoint() }
        return PostureJoint(x: p.x, y: p.y)
    }
    let nose = point(.nose)
    let left = point(.leftShoulder), right = point(.rightShoulder)
    let shoulder = midpoint(left, right)
    let leftHip = point(.leftHip), rightHip = point(.rightHip)
    let hip = midpoint(leftHip, rightHip)
    let ears = [point(.leftEar), point(.rightEar)].compactMap { $0 }
    let ear = ears.max { a, b in abs(a.x - (nose?.x ?? 0)) < abs(b.x - (nose?.x ?? 0)) }
    result.frame.nose = joint(nose)
    result.frame.ear = joint(ear)
    result.frame.shoulder = joint(shoulder)
    result.frame.hip = joint(hip)
    result.frame.span = -1
    if let left, let right { result.frame.span = hypot(left.x - right.x, left.y - right.y) }
    result.points = [nose, ear, left, right, leftHip, rightHip].compactMap { $0 }
    if let face = heads.first, let nose {
        let box = face.boundingBox.insetBy(dx: -face.boundingBox.width * 0.25, dy: -face.boundingBox.height * 0.25)
        if !box.contains(CGPoint(x: nose.x/size.width, y: 1-nose.y/size.height)) {
            // 单张脸与单个人体的位置不一致时，无法确认两者是否属于同一人。
            result.frame.frontal = 0
            result.frame.nose = PostureJoint()
            result.points = []
        }
    }
    return result
}

func classifyHands(_ hands: [VNHumanHandPoseObservation], size: CGSize) throws -> Int32 {
    guard !hands.isEmpty else { return 0 }
    guard hands.count == 1 else { return 1 }
    let points = try hands[0].recognizedPoints(.all)
    typealias Joint = VNHumanHandPoseObservation.JointName
    func point(_ name: Joint) -> CGPoint? {
        guard let p = points[name], p.confidence >= 0.45 else { return nil }
        return CGPoint(x: p.x * size.width, y: p.y * size.height)
    }
    func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x-b.x, a.y-b.y) }
    guard let wrist = point(.wrist), let palm = point(.middleMCP),
          let thumb = point(.thumbTip), let index = point(.indexTip) else { return 1 }
    // 用掌长归一化，避免手靠近镜头时改变识别阈值。
    let scale = distance(wrist, palm)
    guard scale >= 20, distance(thumb, index) <= scale * 0.25 else { return 1 }
    // 指尖接触时，握拳也可能满足距离条件。
    func extended(_ tip: Joint, _ base: Joint) -> Bool {
        guard let end = point(tip), let root = point(base) else { return false }
        return distance(end, wrist) > distance(root, wrist) + scale * 0.5
    }
    let fingers = [extended(.middleTip, .middleMCP), extended(.ringTip, .ringMCP),
                   extended(.littleTip, .littleMCP)]
    return fingers.filter { $0 }.count >= 2 ? 2 : 1
}
