import SwiftUI

@Observable
final class AppState {
    var authService = GoogleAuthService()
    var calendarService: GoogleCalendarService?
    var monitor: MeetingMonitor?
    var soundEnabled = UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true

    func startMonitoring() {
        guard monitor == nil else { return }
        let calendar = GoogleCalendarService(authService: authService)
        let meetingMonitor = MeetingMonitor(calendarService: calendar, authService: authService)

        meetingMonitor.onThresholdCrossed = { [weak self] _, minutes in
            guard let self, self.soundEnabled else { return }
            SoundManager.playForThreshold(minutes: minutes)
        }

        meetingMonitor.onSecondsTick = { [weak self] _, seconds in
            guard let self, self.soundEnabled else { return }
            SoundManager.playForSeconds(seconds: seconds)
        }

        meetingMonitor.onMeetingStarted = { [weak self] _ in
            guard let self, self.soundEnabled else { return }
            SoundManager.playStarted()
        }

        calendarService = calendar
        monitor = meetingMonitor
        meetingMonitor.start()
    }

    func stopMonitoring() {
        monitor?.stop()
        monitor = nil
        calendarService = nil
    }
}

@main
struct MeetingReminderApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MeetingPopoverView(
                authService: appState.authService,
                monitor: appState.monitor,
                calendarService: appState.calendarService,
                soundEnabled: Binding(
                    get: { appState.soundEnabled },
                    set: { newValue in
                        appState.soundEnabled = newValue
                        UserDefaults.standard.set(newValue, forKey: "soundEnabled")
                    }
                ),
                onSignOut: {
                    appState.stopMonitoring()
                    appState.authService.signOut()
                }
            )
        } label: {
            MenuBarLabel(
                state: appState.monitor?.state ?? .idle,
                countdownText: appState.monitor?.countdownText ?? ""
            )
        }
        .menuBarExtraStyle(.window)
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
