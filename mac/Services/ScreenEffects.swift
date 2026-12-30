import AppKit
import SwiftUI

enum ScreenEffect: String, CaseIterable {
    case none, border, glow, message

    var persistent: Bool { self == .border || self == .glow }

    var title: String {
        switch self {
        case .none: "无"
        case .border: "屏幕描边"
        case .glow: "柔光"
        case .message: "文字提示"
        }
    }
}

@MainActor
final class ScreenEffects {
    private var panels: [NSPanel] = []
    private var timeout: Task<Void, Never>?
    private(set) var persistentEffect: ScreenEffect?

    func show(_ effect: ScreenEffect, title: String, detail: String, preview: Bool = false,
              symbol: String = "figure.seated.side", keepVisible: Bool = false, countdown: Int? = nil) {
        let content = EffectView(effect: effect, title: title, detail: detail, symbol: symbol, countdown: countdown)
        if persistentEffect == effect {
            if effect != .message { return }
            if keepVisible {
                for panel in panels {
                    (panel.contentView as? NSHostingView<EffectView>)?.rootView = content
                }
                return
            }
        }
        dismiss()
        guard effect != .none else { return }
        let screens = effect == .message ? [NSScreen.main].compactMap { $0 } : NSScreen.screens
        for screen in screens {
            let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.ignoresMouseEvents = true
            panel.hidesOnDeactivate = false
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: content)
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        if keepVisible || (effect.persistent && !preview) {
            persistentEffect = effect
            return
        }
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(effect == .message ? 3 : 2))
            if !Task.isCancelled { self?.dismiss() }
        }
    }

    func dismiss() {
        persistentEffect = nil
        timeout?.cancel()
        timeout = nil
        for panel in panels { panel.orderOut(nil) }
        panels.removeAll()
    }
}

private struct EffectView: View {
    let effect: ScreenEffect
    let title: String
    let detail: String
    let symbol: String
    let countdown: Int?

    var body: some View {
        ZStack {
            switch effect {
            case .none:
                EmptyView()
            case .border:
                Rectangle().strokeBorder(.orange, lineWidth: 6)
            case .glow:
                ForEach([Edge.top, .bottom, .leading, .trailing], id: \.self) { edge in
                    LinearGradient(colors: [.orange.opacity(0.55), .clear],
                                   startPoint: start(edge), endPoint: end(edge))
                }
            case .message:
                VStack(spacing: 6) {
                    Label(title, systemImage: symbol).font(.title2.bold())
                    if let countdown {
                        Text("\(countdown)")
                            .font(.system(size: 48, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.accentColor)
                            .accessibilityLabel("剩余 \(countdown) 秒")
                    }
                    Text(detail).font(.body)
                }
                .padding(.horizontal, 26).padding(.vertical, 18)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func start(_ edge: Edge) -> UnitPoint {
        switch edge {
        case .top: .top
        case .bottom: .bottom
        case .leading: .leading
        case .trailing: .trailing
        }
    }

    private func end(_ edge: Edge) -> UnitPoint {
        switch edge {
        case .top: UnitPoint(x: 0.5, y: 0.12)
        case .bottom: UnitPoint(x: 0.5, y: 0.88)
        case .leading: UnitPoint(x: 0.12, y: 0.5)
        case .trailing: UnitPoint(x: 0.88, y: 0.5)
        }
    }
}
