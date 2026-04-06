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

