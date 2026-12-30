#if CAMERA_BENCHMARK
import AVFoundation
import Foundation
import os

struct LiveFrameTiming {
    let round: Int
    let captured: Double?
    let callback: Double
    var dispatched = 0.0
}

final class LiveCameraTiming: Sendable {
    static let shared = LiveCameraTiming()

    private struct Format: Hashable, CustomStringConvertible {
        let width: Int
        let height: Int
        let code: OSType

        var description: String {
            let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }
            let fourCC = String(bytes: bytes, encoding: .ascii)
            return "\(width)x\(height)/\(fourCC ?? String(code))"
        }
    }

    private struct Round {
        let id: Int
        let preview: Bool
        let started = LiveCameraTiming.now()
        var received = 0
        var dropped = 0
        var skipped = 0
        var failed = 0
        var previewFailed = 0
        var unusableTimestamps = 0
        var observations = 0
        var formats: Set<Format> = []
        var lastCallback: Double?
        var lastProcessed: Double?
        var drawn: Set<Double> = []
        var values: [String: [Double]] = [:]
    }

    private let current = OSAllocatedUnfairLock(initialState: Optional<Round>.none)

    static func now() -> Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }

    func start(round: Int, preview: Bool) {
        current.withLock { $0 = Round(id: round, preview: preview) }
    }

    func finish() {
        let round = current.withLock { value in
            defer { value = nil }
            return value
        }
        guard let round else { return }
        let counts = [round.received, round.dropped, round.skipped, round.failed, round.previewFailed,
                      round.unusableTimestamps, round.observations]
        let duration = String(format: "%.3f", Self.now() - round.started)
        let fields = ["round", String(round.id), round.preview ? "on" : "off"] + counts.map(String.init) +
            [round.formats.map(\.description).sorted().joined(separator: ","), duration]
        print(fields.joined(separator: "\t"))
        for (name, values) in round.values.sorted(by: { $0.key < $1.key }) {
            let sorted = values.sorted()
            let count = sorted.count
            let p50 = (sorted[(count - 1) / 2] + sorted[count / 2]) / 2
            let p90 = sorted[(count * 9 + 9) / 10 - 1]
            print(String(format: "metric\t%d\t%@\t%d\t%.4f\t%.4f", round.id, name, count, p50, p90))
        }
        fflush(stdout)
    }

    func delivered(at time: Double, selected: Bool, validBuffer: Bool) -> Int? {
        current.withLock { round in
            guard round != nil else { return nil }
            round?.received += 1
            if let previous = round?.lastCallback {
                round?.values["callback_interval", default: []].append((time - previous) * 1e3)
            }
            round?.lastCallback = time
            if !selected { round?.skipped += 1; return nil }
            if !validBuffer { round?.failed += 1; return nil }
            return round?.id
        }
    }

    func dropped() { current.withLock { $0?.dropped += 1 } }
    func failed(_ round: Int) { current.withLock { if $0?.id == round { $0?.failed += 1 } } }

    func processed(_ frame: LiveFrameTiming, vision: Double, conversion: Double?,
                   previewFailed: Bool, hasObservation: Bool, width: Int, height: Int, format: OSType) {
        current.withLock { round in
            guard round?.id == frame.round else { return }
            if let captured = frame.captured {
                round?.values["capture_to_callback", default: []].append((frame.callback - captured) * 1e3)
            } else {
                round?.unusableTimestamps += 1
            }
            if let previous = round?.lastProcessed {
                round?.values["processed_interval", default: []].append((frame.callback - previous) * 1e3)
            }
            round?.lastProcessed = frame.callback
            round?.values["vision", default: []].append(vision * 1e3)
            if let conversion { round?.values["preview_conversion", default: []].append(conversion * 1e3) }
            if previewFailed { round?.previewFailed += 1 }
            if hasObservation { round?.observations += 1 }
            round?.formats.insert(Format(width: width, height: height, code: format))
        }
    }

    func published(_ frame: LiveFrameTiming, at start: Double, go: Double, end: Double) {
        current.withLock { round in
            guard round?.id == frame.round else { return }
            round?.values["main_queue", default: []].append((start - frame.dispatched) * 1e3)
            round?.values["go", default: []].append(go * 1e3)
            round?.values["callback_to_publish", default: []].append((end - frame.callback) * 1e3)
            if let captured = frame.captured {
                round?.values["capture_to_publish", default: []].append((end - captured) * 1e3)
            }
        }
    }

    func drew(_ frame: LiveFrameTiming, from start: Double, to end: Double) {
        current.withLock { round in
            guard round?.id == frame.round, round?.drawn.insert(frame.callback).inserted == true else { return }
            round?.values["canvas", default: []].append((end - start) * 1e3)
            if let captured = frame.captured {
                round?.values["capture_to_canvas", default: []].append((end - captured) * 1e3)
            }
        }
    }
}
#endif
