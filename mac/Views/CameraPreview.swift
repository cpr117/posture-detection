import SwiftUI

struct CameraPreview: View {
    let pose: Observation?

    var body: some View {
        Canvas { context, size in
            guard let pose, let image = pose.image else { return }
#if CAMERA_BENCHMARK
            let started = LiveCameraTiming.now()
#endif
            let scale = min(size.width / CGFloat(image.width), size.height / CGFloat(image.height))
            let width = CGFloat(image.width) * scale
            let height = CGFloat(image.height) * scale
            let frame = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                               width: width, height: height)
            context.draw(Image(decorative: image, scale: 1), in: frame)
            for point in pose.points {
                let marker = CGRect(x: frame.minX + point.x * scale - 4, y: frame.minY + point.y * scale - 4,
                                    width: 8, height: 8)
                let circle = Path(ellipseIn: marker)
                context.fill(circle, with: .color(.mint))
                context.stroke(circle, with: .color(.white), lineWidth: 1.5)
            }
#if CAMERA_BENCHMARK
            if let timing = pose.timing {
                LiveCameraTiming.shared.drew(timing, from: started, to: LiveCameraTiming.now())
            }
#endif
        }
        .background(.black)
        .allowsHitTesting(false)
    }
}
