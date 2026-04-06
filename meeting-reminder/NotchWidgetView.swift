import SwiftUI

struct NotchWidgetView: View {
    let meetingTitle: String
    let countdownText: String
    let state: MeetingState
    let meetingLink: URL?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "video.fill")
                .font(.system(size: 13))
                .foregroundStyle(accentColor)

            Text(meetingTitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(countdownText)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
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
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.green)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(height: 50)
        .background(
            NotchShape()
                .fill(.black)
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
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

/// Shape that looks like an extension of the MacBook notch —
/// flat top edge, rounded bottom corners
struct NotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 14
        var path = Path()
        // Start at top-left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        // Top edge (flat, connects to notch)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        // Right edge down to bottom-right corner
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        // Bottom-right rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        // Bottom edge
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        // Bottom-left rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        // Left edge back to top
        path.closeSubpath()
        return path
    }
}
