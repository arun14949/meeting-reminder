import SwiftUI

struct MeetingPopoverView: View {
    let authService: GoogleAuthService
    let monitor: MeetingMonitor?
    let calendarService: GoogleCalendarService?
    @Binding var soundEnabled: Bool
    let onSignOut: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if authService.isSignedIn {
                signedInContent
            } else {
                signedOutContent
            }

            Divider()
                .padding(.vertical, 8)

            bottomBar
        }
        .padding(16)
        .frame(width: 300)
    }

    // MARK: - Signed In

    @ViewBuilder
    private var signedInContent: some View {
        if let monitor, let event = currentEvent(from: monitor.state) {
            meetingCard(event: event, monitor: monitor)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
                Text("No upcoming meetings")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        }
    }

    private func meetingCard(event: CalendarEvent, monitor: MeetingMonitor) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Title
            Text(event.title)
                .font(.headline)
                .lineLimit(2)

            // Time
            Text(event.startTime, style: .time)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            // Countdown
            Text(monitor.countdownText)
                .font(.system(size: 32, weight: .bold, design: .monospaced))
                .foregroundStyle(accentColor(for: monitor.state))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 4)

            // Join button — primary CTA
            if let url = event.meetingLink ?? event.calendarLink {
                Button(action: {
                    NSWorkspace.shared.open(url)
                }) {
                    Text(event.meetingLink != nil ? "Join Meeting" : "Open in Calendar")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(event.meetingLink != nil ? Color.green : Color.blue)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Next Meeting (no active countdown, but has upcoming)

    private func nextMeetingCard(event: CalendarEvent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Next")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(event.title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
            Text(event.startTime, style: .time)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Signed Out

    private var signedOutContent: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Button("Sign in with Google") {
                authService.signIn()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if authService.isSignedIn {
                Toggle("Sound Alerts", isOn: $soundEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                if authService.isSignedIn {
                    Button("Refresh") {
                        Task { await calendarService?.fetchUpcomingEvents() }
                    }
                    .controlSize(.small)
                }

                Spacer()

                if authService.isSignedIn {
                    Button("Sign Out") {
                        onSignOut()
                    }
                    .controlSize(.small)
                }

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .controlSize(.small)
            }
        }
    }

    // MARK: - Helpers

    private func currentEvent(from state: MeetingState) -> CalendarEvent? {
        switch state {
        case .approaching(let e), .soon(let e), .imminent(let e), .started(let e):
            return e
        case .idle:
            return nil
        }
    }

    private func accentColor(for state: MeetingState) -> Color {
        switch state {
        case .approaching: .gray
        case .soon: .yellow
        case .imminent: .red
        case .started: .orange
        case .idle: .gray
        }
    }
}
