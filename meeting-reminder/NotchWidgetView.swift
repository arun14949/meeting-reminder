import SwiftUI

struct NotchWidgetView: View {
    let meetingTitle: String
    let countdownText: String
    let state: MeetingState
    let meetingLink: URL?

    var body: some View {
        HStack(spacing: 10) {
            // Left side: outside the notch area
            HStack(spacing: 6) {
                Image(systemName: "video.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(accentColor)

                Text(meetingTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .frame(maxWidth: 120, alignment: .leading)
            }

            Spacer(minLength: 4)

            // Notch gap — center area stays empty to respect the camera
            // This is approximately where the notch hardware is

            Spacer(minLength: 4)

            // Right side: outside the notch area
            HStack(spacing: 8) {
                Text(countdownText)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(accentColor)
                    .opacity(isPulsing ? 0.5 : 1.0)
                    .animation(
                        isPulsing ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .default,
                        value: isPulsing
                    )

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
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color.green)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(width: 380, height: 44)
        .background(
            ExpandedNotchShape()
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

/// Shape that mimics an expanded notch — wider than the real notch
/// with the real notch's rounded bottom edges flowing into a wider pill shape
struct ExpandedNotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cornerRadius: CGFloat = 18

        var path = Path()

        // Flat top edge (connects to the top of the screen / notch area)
        path.move(to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cornerRadius, y: rect.minY))

        // Top-right corner curving inward (like notch edges)
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + cornerRadius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )

        // Right edge
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cornerRadius))

        // Bottom-right rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - cornerRadius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: rect.minX + cornerRadius, y: rect.maxY))

        // Bottom-left rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - cornerRadius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )

        // Left edge
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cornerRadius))

        // Top-left corner curving inward
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
