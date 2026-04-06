import SwiftUI

@Observable
final class AppState {
    var authService = GoogleAuthService()
    var calendarService: GoogleCalendarService?
    var monitor: MeetingMonitor?
    let notchWindow = NotchWidgetWindow()
    var soundEnabled = UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true
    private var widgetTimer: Timer?

    func startMonitoring() {
        guard monitor == nil else { return }
        let calendar = GoogleCalendarService(authService: authService)
        let meetingMonitor = MeetingMonitor(calendarService: calendar, authService: authService)

        meetingMonitor.onThresholdCrossed = { [weak self] _, minutes in
            guard let self, self.soundEnabled else { return }
            SoundManager.playForThreshold(minutes: minutes)
        }

        calendarService = calendar
        monitor = meetingMonitor
        meetingMonitor.start()

        widgetTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.updateNotchWidget()
        }
    }

    func stopMonitoring() {
        monitor?.stop()
        monitor = nil
        calendarService = nil
        widgetTimer?.invalidate()
        widgetTimer = nil
        notchWindow.hide()
    }

    private func updateNotchWidget() {
        guard let monitor else { return }
        switch monitor.state {
        case .approaching(let event), .soon(let event), .imminent(let event), .started(let event):
            let view = NotchWidgetView(
                meetingTitle: event.title,
                countdownText: monitor.countdownText,
                state: monitor.state,
                meetingLink: event.meetingLink
            )
            notchWindow.show(with: view)
        case .idle:
            if notchWindow.isVisible {
                notchWindow.hide()
            }
        }
    }
}

@main
struct MeetingReminderApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Meeting Reminder", systemImage: "calendar.badge.clock", isInserted: .constant(true)) {
            if appState.authService.isSignedIn {
                if let error = appState.calendarService?.lastFetchError {
                    Text("Error: \(error)")
                        .foregroundStyle(.red)
                }
                let eventCount = appState.calendarService?.events.count ?? 0
                let hasToken = appState.authService.accessToken != nil
                Text("\(eventCount) events | token: \(hasToken ? "yes" : "no")")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                if let debug = appState.calendarService?.debugInfo, !debug.isEmpty {
                    Text(debug)
                        .foregroundStyle(.secondary)
                        .font(.caption2)
                        .lineLimit(5)
                }
                Divider()
                if let nextEvent = appState.monitor?.nextEvent {
                    Text("\(nextEvent.title)")
                        .font(.headline)
                    Text(nextEvent.startTime, style: .time)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No upcoming meetings")
                        .foregroundStyle(.secondary)
                }
                Divider()
                Toggle("Sound Alerts", isOn: Binding(
                    get: { appState.soundEnabled },
                    set: { newValue in
                        appState.soundEnabled = newValue
                        UserDefaults.standard.set(newValue, forKey: "soundEnabled")
                    }
                ))
                Button("Refresh Now") {
                    Task {
                        await appState.calendarService?.fetchUpcomingEvents()
                    }
                }
                Divider()
                Button("Sign Out") {
                    appState.stopMonitoring()
                    appState.authService.signOut()
                }
            } else {
                Button("Sign in with Google") {
                    appState.authService.signIn()
                }
            }
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onChange(of: appState.authService.isSignedIn) { _, signedIn in
            if signedIn {
                appState.startMonitoring()
            }
        }
    }

    init() {
        let state = appState
        DispatchQueue.main.async {
            state.authService.restoreSessionIfNeeded()
            if state.authService.isSignedIn {
                state.startMonitoring()
            }
        }
    }
}
