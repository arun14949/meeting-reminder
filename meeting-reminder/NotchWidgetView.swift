import SwiftUI

struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color
    let maxWidth: CGFloat

    @State private var offset: CGFloat = 0
    @State private var textSize: CGSize = .zero

    private var shouldScroll: Bool { textSize.width > maxWidth }

    var body: some View {
        let scrollDistance = textSize.width + 40

        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let resolved = context.resolve(
                    Text(text).font(font).foregroundStyle(color)
                )
                let textW = resolved.measure(in: CGSize(width: .infinity, height: size.height)).width

                if textW <= size.width {
                    // Static — fits, draw once centered-left
                    context.draw(resolved, at: CGPoint(x: 0, y: size.height / 2), anchor: .leading)
                } else {
                    // Scrolling — draw two copies
                    let totalW = textW + 40
                    let elapsed = timeline.date.timeIntervalSinceReferenceDate
                    let speed: Double = 25
                    let pause: Double = 2.0
                    let cycleTime = totalW / speed + pause
                    let t = elapsed.truncatingRemainder(dividingBy: cycleTime)
                    let scrollT = max(0, t - pause)
                    let x = -scrollT * speed

                    context.draw(resolved, at: CGPoint(x: x, y: size.height / 2), anchor: .leading)
                    context.draw(resolved, at: CGPoint(x: x + totalW, y: size.height / 2), anchor: .leading)
                }
            }
        }
        .frame(width: maxWidth, height: 16)
    }
}

struct NotchWidgetView: View {
    let meetingTitle: String
    let countdownText: String
    let state: MeetingState
    let meetingLink: URL?

    var body: some View {
        HStack(spacing: 8) {
            // Left: icon + scrolling title
            HStack(spacing: 6) {
                Image(systemName: "video.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(accentColor)
                    .shadow(color: accentColor.opacity(0.6), radius: 4)

                MarqueeText(
                    text: meetingTitle,
                    font: .system(size: 12, weight: .medium),
                    color: .white.opacity(0.9),
                    maxWidth: 130
                )
            }

            Spacer(minLength: 2)

            // Right: countdown + join
            HStack(spacing: 6) {
                Text(countdownText)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(accentColor)
                    .shadow(color: accentColor.opacity(0.5), radius: isPulsing ? 6 : 0)
                    .opacity(isPulsing ? 0.5 : 1.0)
                    .animation(
                        isPulsing ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : .default,
                        value: isPulsing
                    )
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.3), value: countdownText)

                if let meetingLink {
                    Button(action: {
                        NSWorkspace.shared.open(meetingLink)
                    }) {
                        Text("Join")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color.green)
                                    .shadow(color: .green.opacity(0.4), radius: 3)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(width: 350, height: 44)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 14,
                bottomTrailingRadius: 14,
                topTrailingRadius: 0
            )
            .fill(.black)
        )
    }

    private var accentColor: Color {
        switch state {
        case .approaching: .gray
        case .soon: .yellow
        case .imminent: .red
        case .started: .orange
        case .idle: .gray
        }
    }

    private var isPulsing: Bool {
        if case .imminent = state { return true }
        return false
    }
}
