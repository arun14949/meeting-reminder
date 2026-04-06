import SwiftUI

@main
struct MeetingReminderApp: App {
    var body: some Scene {
        MenuBarExtra("Meeting Reminder", systemImage: "calendar.badge.clock") {
            Text("Meeting Reminder")
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
