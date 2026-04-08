import SwiftUI

struct MenuBarLabel: View {
    let state: MeetingState
    let countdownText: String

    var body: some View {
        switch state {
        case .idle:
            Image(systemName: "calendar.badge.clock")
        case .imminent:
            HStack(spacing: 4) {
                Image(systemName: "video.fill")
                Text(countdownText)
                    .monospacedDigit()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(.red))
        default:
            HStack(spacing: 4) {
                Image(systemName: "video.fill")
                Text(countdownText)
                    .monospacedDigit()
            }
        }
    }
}
