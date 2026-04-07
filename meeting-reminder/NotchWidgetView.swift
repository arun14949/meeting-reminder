import SwiftUI

struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color
    let maxWidth: CGFloat

    @State private var textWidth: CGFloat = 0
    @State private var offset: CGFloat = 0
    @State private var animating = false

    var body: some View {
        GeometryReader { geo in
            let shouldScroll = textWidth > geo.size.width
            HStack(spacing: 30) {
                Text(text)
                    .font(font)
                    .foregroundStyle(color)
                    .fixedSize()
                    .background(GeometryReader { textGeo in
                        Color.clear.onAppear {
                            textWidth = textGeo.size.width
                        }
                    })
                if shouldScroll {
                    Text(text)
                        .font(font)
                        .foregroundStyle(color)
                        .fixedSize()
                }
            }
            .offset(x: shouldScroll ? offset : 0)
            .onAppear {
                if shouldScroll { startAnimation() }
            }
            .onChange(of: text) { _, _ in
                offset = 0
                animating = false
                textWidth = 0
            }
        }
        .frame(width: maxWidth)
        .clipped()
    }

    private func startAnimation() {
        guard !animating else { return }
        animating = true
        let scrollDistance = textWidth + 30
        withAnimation(
            .linear(duration: Double(scrollDistance) / 30.0)
            .delay(1.5)
            .repeatForever(autoreverses: false)
        ) {
            offset = -scrollDistance
        }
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
                    .font(.system(size: 11))
                    .foregroundStyle(accentColor)
                    .shadow(color: accentColor.opacity(0.6), radius: 4)

                MarqueeText(
                    text: meetingTitle,
                    font: .system(size: 11, weight: .medium),
                    color: .white.opacity(0.9),
                    maxWidth: 110
                )
                .frame(height: 16)
            }

            Spacer(minLength: 4)

            // Right: countdown + join
            HStack(spacing: 6) {
                Text(countdownText)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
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
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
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
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .frame(width: 340, height: 38)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 12,
                bottomTrailingRadius: 12,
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
