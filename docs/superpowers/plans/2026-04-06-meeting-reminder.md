# Meeting Reminder Countdown Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS notch-anchored countdown widget that alerts you before Google Calendar meetings start.

**Architecture:** Menu bar agent app (no dock icon) with a floating NSPanel anchored to the MacBook notch. Uses ASWebAuthenticationSession for Google OAuth, raw URLSession for Calendar API. MeetingMonitor drives UI state and sound alerts via a timer-based state machine.

**Tech Stack:** Swift, SwiftUI, AppKit (NSPanel), ASWebAuthenticationSession, URLSession, Keychain Services, NSSound. Zero external dependencies.

---

## File Structure

All source files live in: `meeting-reminder/meeting-reminder/meeting-reminder/`  
(This directory uses `PBXFileSystemSynchronizedRootGroup` — Xcode auto-discovers new files.)

| File | Responsibility |
|------|---------------|
| `meeting_reminderApp.swift` | Modify: app entry point, MenuBarExtra, manages notch window lifecycle |
| `GoogleAuthService.swift` | Create: OAuth 2.0 flow via ASWebAuthenticationSession, token storage in Keychain |
| `GoogleCalendarService.swift` | Create: fetches events from Google Calendar REST API, adaptive polling |
| `CalendarEvent.swift` | Create: model for calendar events, JSON decoding |
| `MeetingMonitor.swift` | Create: state machine tracking countdown, emits state changes |
| `NotchWidgetWindow.swift` | Create: NSPanel setup, positioning relative to notch |
| `NotchWidgetView.swift` | Create: SwiftUI countdown UI rendered inside the notch panel |
| `SoundManager.swift` | Create: plays system sounds at thresholds |
| `KeychainHelper.swift` | Create: thin wrapper for storing/reading OAuth tokens in Keychain |
| `ContentView.swift` | Delete: not needed (menu bar app, no main window) |
| `Info.plist` | Create: LSUIElement, URL scheme for OAuth redirect |
| `meeting_reminder.entitlements` | Create: network access, keychain entitlements |

---

### Task 1: Project Configuration — LSUIElement, Entitlements, Info.plist

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/Info.plist`
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminder.entitlements`
- Modify: `meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj/project.pbxproj`
- Delete: `meeting-reminder/meeting-reminder/meeting-reminder/ContentView.swift`

- [ ] **Step 1: Create Info.plist with LSUIElement and OAuth URL scheme**

Create `meeting-reminder/meeting-reminder/meeting-reminder/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>LSUIElement</key>
    <true/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>com.inspiredmonster.meeting-reminder</string>
            </array>
            <key>CFBundleURLName</key>
            <string>Google OAuth Redirect</string>
        </dict>
    </array>
</dict>
</plist>
```

- [ ] **Step 2: Create entitlements file**

Create `meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminder.entitlements`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
    <key>keychain-access-groups</key>
    <array>
        <string>$(AppIdentifierPrefix)com.inspiredmonster.meeting-reminder</string>
    </array>
</dict>
</plist>
```

- [ ] **Step 3: Update pbxproj to reference Info.plist and entitlements**

Add these build settings to BOTH Debug and Release target configurations (the `XCBuildConfiguration` sections for `72957F1D` and `72957F1E`):

```
INFOPLIST_FILE = "meeting-reminder/Info.plist";
CODE_SIGN_ENTITLEMENTS = "meeting-reminder/meeting_reminder.entitlements";
```

Remove `GENERATE_INFOPLIST_FILE = YES;` from both target configurations since we're providing our own.

Also add to the `INFOPLIST_KEY` entries in both:
```
INFOPLIST_KEY_LSUIElement = YES;
```

- [ ] **Step 4: Delete ContentView.swift**

Delete `meeting-reminder/meeting-reminder/meeting-reminder/ContentView.swift` — this app has no main window.

- [ ] **Step 5: Stub out the app entry point temporarily**

Replace `meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminderApp.swift` with:

```swift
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
```

- [ ] **Step 6: Build to verify configuration**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 7: Commit**

```bash
git add -A
git commit -m "feat: configure menu bar agent app with LSUIElement and entitlements"
```

---

### Task 2: Keychain Helper

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/KeychainHelper.swift`

- [ ] **Step 1: Create KeychainHelper**

Create `meeting-reminder/meeting-reminder/meeting-reminder/KeychainHelper.swift`:

```swift
import Foundation
import Security

enum KeychainHelper {
    static func save(key: String, data: Data) -> Bool {
        delete(key: key)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.inspiredmonster.meeting-reminder",
            kSecValueData as String: data
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func load(key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.inspiredmonster.meeting-reminder",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    @discardableResult
    static func delete(key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.inspiredmonster.meeting-reminder"
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static func saveString(key: String, value: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        return save(key: key, data: data)
    }

    static func loadString(key: String) -> String? {
        guard let data = load(key: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/KeychainHelper.swift
git commit -m "feat: add Keychain helper for secure token storage"
```

---

### Task 3: Google OAuth Service

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/GoogleAuthService.swift`

- [ ] **Step 1: Create GoogleAuthService**

Create `meeting-reminder/meeting-reminder/meeting-reminder/GoogleAuthService.swift`:

```swift
import Foundation
import AuthenticationServices

@Observable
final class GoogleAuthService: NSObject {
    var isSignedIn: Bool = false
    private(set) var accessToken: String?

    private let clientID = "YOUR_CLIENT_ID" // User must replace with their Google Cloud OAuth client ID
    private let clientSecret = "YOUR_CLIENT_SECRET" // User must replace
    private let redirectURI = "com.inspiredmonster.meeting-reminder:/oauth2callback"
    private let tokenEndpoint = "https://oauth2.googleapis.com/token"
    private let authEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    private let scope = "https://www.googleapis.com/auth/calendar.readonly"

    private let keychainRefreshTokenKey = "google_refresh_token"
    private let keychainAccessTokenKey = "google_access_token"
    private let keychainExpiryKey = "google_token_expiry"

    override init() {
        super.init()
        if let refreshToken = KeychainHelper.loadString(key: keychainRefreshTokenKey) {
            isSignedIn = true
            if let accessToken = KeychainHelper.loadString(key: keychainAccessTokenKey),
               let expiryString = KeychainHelper.loadString(key: keychainExpiryKey),
               let expiry = Double(expiryString),
               Date().timeIntervalSince1970 < expiry {
                self.accessToken = accessToken
            } else {
                Task { await refreshAccessToken(refreshToken: refreshToken) }
            }
        }
    }

    func signIn() {
        var components = URLComponents(string: authEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]

        let session = ASWebAuthenticationSession(
            url: components.url!,
            callbackURLScheme: "com.inspiredmonster.meeting-reminder"
        ) { [weak self] callbackURL, error in
            guard let self, let callbackURL, error == nil else { return }
            guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value else { return }
            Task { await self.exchangeCodeForTokens(code: code) }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        session.start()
    }

    func signOut() {
        KeychainHelper.delete(key: keychainRefreshTokenKey)
        KeychainHelper.delete(key: keychainAccessTokenKey)
        KeychainHelper.delete(key: keychainExpiryKey)
        accessToken = nil
        isSignedIn = false
    }

    func getValidAccessToken() async -> String? {
        if let accessToken,
           let expiryString = KeychainHelper.loadString(key: keychainExpiryKey),
           let expiry = Double(expiryString),
           Date().timeIntervalSince1970 < expiry {
            return accessToken
        }
        guard let refreshToken = KeychainHelper.loadString(key: keychainRefreshTokenKey) else {
            return nil
        }
        await refreshAccessToken(refreshToken: refreshToken)
        return accessToken
    }

    private func exchangeCodeForTokens(code: String) async {
        let params = [
            "code": code,
            "client_id": clientID,
            "client_secret": clientSecret,
            "redirect_uri": redirectURI,
            "grant_type": "authorization_code"
        ]
        await performTokenRequest(params: params, saveRefreshToken: true)
    }

    private func refreshAccessToken(refreshToken: String) async {
        let params = [
            "refresh_token": refreshToken,
            "client_id": clientID,
            "client_secret": clientSecret,
            "grant_type": "refresh_token"
        ]
        await performTokenRequest(params: params, saveRefreshToken: false)
    }

    private func performTokenRequest(params: [String: String], saveRefreshToken: Bool) async {
        var request = URLRequest(url: URL(string: tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = params.map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let newAccessToken = json["access_token"] as? String,
              let expiresIn = json["expires_in"] as? Double else {
            return
        }

        accessToken = newAccessToken
        let expiry = Date().timeIntervalSince1970 + expiresIn - 60
        KeychainHelper.saveString(key: keychainAccessTokenKey, value: newAccessToken)
        KeychainHelper.saveString(key: keychainExpiryKey, value: String(expiry))

        if saveRefreshToken, let refreshToken = json["refresh_token"] as? String {
            KeychainHelper.saveString(key: keychainRefreshTokenKey, value: refreshToken)
        }
        isSignedIn = true
    }
}

extension GoogleAuthService: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        NSApplication.shared.keyWindow ?? ASPresentationAnchor()
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/GoogleAuthService.swift
git commit -m "feat: add Google OAuth service with ASWebAuthenticationSession"
```

---

### Task 4: Calendar Event Model & Google Calendar Service

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/CalendarEvent.swift`
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/GoogleCalendarService.swift`

- [ ] **Step 1: Create CalendarEvent model**

Create `meeting-reminder/meeting-reminder/meeting-reminder/CalendarEvent.swift`:

```swift
import Foundation

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date

    var timeUntilStart: TimeInterval {
        startTime.timeIntervalSinceNow
    }

    var minutesUntilStart: Int {
        Int(ceil(timeUntilStart / 60))
    }
}

struct GoogleEventsResponse: Decodable {
    let items: [GoogleEvent]?
}

struct GoogleEvent: Decodable {
    let id: String?
    let summary: String?
    let start: GoogleEventDateTime?
    let end: GoogleEventDateTime?
    let status: String?
    let attendees: [GoogleAttendee]?

    struct GoogleEventDateTime: Decodable {
        let dateTime: String?
        let date: String?
    }

    struct GoogleAttendee: Decodable {
        let email: String?
        let responseStatus: String?
        let `self`: Bool?

        enum CodingKeys: String, CodingKey {
            case email, responseStatus
            case `self` = "self"
        }
    }

    func toCalendarEvent() -> CalendarEvent? {
        guard let id,
              let summary,
              let startDateTimeString = start?.dateTime,
              let endDateTimeString = end?.dateTime else {
            return nil
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        guard let startDate = formatter.date(from: startDateTimeString),
              let endDate = formatter.date(from: endDateTimeString) else {
            return nil
        }

        // Skip if user declined
        if let attendees, let selfAttendee = attendees.first(where: { $0.`self` == true }) {
            if selfAttendee.responseStatus == "declined" {
                return nil
            }
        }

        // Skip cancelled events
        if status == "cancelled" { return nil }

        return CalendarEvent(id: id, title: summary, startTime: startDate, endTime: endDate)
    }
}
```

- [ ] **Step 2: Create GoogleCalendarService**

Create `meeting-reminder/meeting-reminder/meeting-reminder/GoogleCalendarService.swift`:

```swift
import Foundation

@Observable
final class GoogleCalendarService {
    private let authService: GoogleAuthService
    private let calendarEndpoint = "https://www.googleapis.com/calendar/v3/calendars/primary/events"

    var events: [CalendarEvent] = []
    var lastFetchError: String?

    init(authService: GoogleAuthService) {
        self.authService = authService
    }

    func fetchUpcomingEvents() async {
        guard let token = await authService.getValidAccessToken() else {
            lastFetchError = "Not signed in"
            return
        }

        let now = Date()
        let tomorrow = Calendar.current.date(byAdding: .hour, value: 24, to: now)!
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        var components = URLComponents(string: calendarEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "timeMin", value: formatter.string(from: now)),
            URLQueryItem(name: "timeMax", value: formatter.string(from: tomorrow)),
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "maxResults", value: "10")
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                lastFetchError = "API error"
                return
            }
            let decoded = try JSONDecoder().decode(GoogleEventsResponse.self, from: data)
            events = (decoded.items ?? []).compactMap { $0.toCalendarEvent() }
                .filter { $0.startTime > now }
                .sorted { $0.startTime < $1.startTime }
            lastFetchError = nil
        } catch {
            lastFetchError = error.localizedDescription
        }
    }
}
```

- [ ] **Step 3: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/CalendarEvent.swift meeting-reminder/meeting-reminder/meeting-reminder/GoogleCalendarService.swift
git commit -m "feat: add calendar event model and Google Calendar API service"
```

---

### Task 5: Meeting Monitor — State Machine

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/MeetingMonitor.swift`

- [ ] **Step 1: Create MeetingMonitor**

Create `meeting-reminder/meeting-reminder/meeting-reminder/MeetingMonitor.swift`:

```swift
import Foundation
import Combine

enum MeetingState: Equatable {
    case idle
    case approaching(CalendarEvent) // 15-5 min
    case soon(CalendarEvent)        // 5-1 min
    case imminent(CalendarEvent)    // < 1 min
    case started(CalendarEvent)     // 0-2 min past start
}

@Observable
final class MeetingMonitor {
    var state: MeetingState = .idle
    var countdownText: String = ""
    var nextEvent: CalendarEvent?

    private let calendarService: GoogleCalendarService
    private let authService: GoogleAuthService
    private var pollTimer: Timer?
    private var countdownTimer: Timer?
    private var firedThresholds: Set<String> = []

    var onThresholdCrossed: ((CalendarEvent, Int) -> Void)?

    init(calendarService: GoogleCalendarService, authService: GoogleAuthService) {
        self.calendarService = calendarService
        self.authService = authService
    }

    func start() {
        startCountdownTimer()
        Task { await fetchAndSchedule() }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    private func startCountdownTimer() {
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateState()
        }
    }

    private func fetchAndSchedule() async {
        guard authService.isSignedIn else {
            schedulePoll(interval: 300)
            return
        }

        await calendarService.fetchUpcomingEvents()
        updateState()

        let interval: TimeInterval = if let next = calendarService.events.first,
            next.minutesUntilStart <= 30 { 60 } else { 300 }
        schedulePoll(interval: interval)
    }

    private func schedulePoll(interval: TimeInterval) {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { await self?.fetchAndSchedule() }
        }
    }

    private func updateState() {
        guard let event = calendarService.events.first else {
            state = .idle
            nextEvent = nil
            countdownText = ""
            return
        }

        nextEvent = event
        let minutes = event.timeUntilStart / 60
        let seconds = event.timeUntilStart

        let previousState = state

        if seconds <= 0 && seconds > -120 {
            state = .started(event)
            countdownText = "Started"
        } else if seconds <= 0 {
            state = .idle
            countdownText = ""
            firedThresholds.removeAll()
        } else if minutes <= 1 {
            state = .imminent(event)
            let secs = Int(seconds)
            countdownText = String(format: "0:%02d", secs)
            checkThreshold(event: event, minutes: 1)
        } else if minutes <= 5 {
            state = .soon(event)
            countdownText = "in \(Int(ceil(minutes))) min"
            checkThreshold(event: event, minutes: 5)
        } else if minutes <= 15 {
            state = .approaching(event)
            countdownText = "in \(Int(ceil(minutes))) min"
        } else {
            state = .idle
            countdownText = ""
        }

        if state != previousState && state == .idle {
            firedThresholds.removeAll()
        }
    }

    private func checkThreshold(event: CalendarEvent, minutes: Int) {
        let key = "\(event.id)_\(minutes)"
        guard !firedThresholds.contains(key) else { return }
        firedThresholds.insert(key)
        onThresholdCrossed?(event, minutes)
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/MeetingMonitor.swift
git commit -m "feat: add MeetingMonitor state machine with adaptive polling"
```

---

### Task 6: Sound Manager

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/SoundManager.swift`

- [ ] **Step 1: Create SoundManager**

Create `meeting-reminder/meeting-reminder/meeting-reminder/SoundManager.swift`:

```swift
import AppKit

enum SoundManager {
    static func playForThreshold(minutes: Int) {
        switch minutes {
        case 5:
            playSound(named: "Glass", times: 1)
        case 1:
            playSound(named: "Ping", times: 2)
        default:
            break
        }
    }

    private static func playSound(named name: String, times: Int) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.play()
        if times > 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                guard let sound2 = NSSound(named: NSSound.Name(name)) else { return }
                sound2.play()
            }
        }
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/SoundManager.swift
git commit -m "feat: add SoundManager for threshold alert sounds"
```

---

### Task 7: Notch Widget — NSPanel Window

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetWindow.swift`

- [ ] **Step 1: Create NotchWidgetWindow**

Create `meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetWindow.swift`:

```swift
import AppKit
import SwiftUI

final class NotchWidgetWindow {
    private var panel: NSPanel?

    func show(with content: some View) {
        if panel != nil {
            updateContent(with: content)
            return
        }

        let hostingView = NSHostingView(rootView: AnyView(content))
        let widgetWidth: CGFloat = 280
        let widgetHeight: CGFloat = 70

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: widgetWidth, height: widgetHeight),
            styleMask: [.borderless, .nonactivatingPanel, .hudWindow],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.isMovableByWindowBackground = false
        panel.contentView = hostingView

        positionAtNotch(panel: panel, width: widgetWidth, height: widgetHeight)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        self.panel = panel
    }

    func updateContent(with content: some View) {
        panel?.contentView = NSHostingView(rootView: AnyView(content))
    }

    func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.panel?.orderOut(nil)
            self?.panel = nil
        })
    }

    var isVisible: Bool {
        panel != nil
    }

    private func positionAtNotch(panel: NSPanel, width: CGFloat, height: CGFloat) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        // Menu bar height
        let menuBarHeight = screenFrame.maxY - visibleFrame.maxY

        // Center horizontally, position just below menu bar
        let x = screenFrame.midX - width / 2
        let y = screenFrame.maxY - menuBarHeight - height

        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetWindow.swift
git commit -m "feat: add NotchWidgetWindow with notch-anchored positioning"
```

---

### Task 8: Notch Widget — SwiftUI View

**Files:**
- Create: `meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetView.swift`

- [ ] **Step 1: Create NotchWidgetView**

Create `meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetView.swift`:

```swift
import SwiftUI

struct NotchWidgetView: View {
    let meetingTitle: String
    let countdownText: String
    let state: MeetingState

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "video.fill")
                .font(.system(size: 16))
                .foregroundStyle(accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(meetingTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(countdownText)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(accentColor)
                    .opacity(isPulsing ? 0.5 : 1.0)
                    .animation(
                        isPulsing ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .default,
                        value: isPulsing
                    )
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(width: 280, height: 70)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
        )
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 16,
                bottomTrailingRadius: 16,
                topTrailingRadius: 0
            )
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
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/NotchWidgetView.swift
git commit -m "feat: add NotchWidgetView with escalating color and pulse animation"
```

---

### Task 9: Wire Everything Together — App Entry Point

**Files:**
- Modify: `meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminderApp.swift`

- [ ] **Step 1: Rewrite app entry point with full wiring**

Replace `meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminderApp.swift` with:

```swift
import SwiftUI

@main
struct MeetingReminderApp: App {
    @State private var authService = GoogleAuthService()
    @State private var calendarService: GoogleCalendarService?
    @State private var monitor: MeetingMonitor?
    private let notchWindow = NotchWidgetWindow()
    @State private var soundEnabled = UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true

    var body: some Scene {
        MenuBarExtra("Meeting Reminder", systemImage: "calendar.badge.clock") {
            if authService.isSignedIn {
                if let nextEvent = monitor?.nextEvent {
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
                    get: { soundEnabled },
                    set: { newValue in
                        soundEnabled = newValue
                        UserDefaults.standard.set(newValue, forKey: "soundEnabled")
                    }
                ))
                Divider()
                Button("Sign Out") {
                    monitor?.stop()
                    authService.signOut()
                    notchWindow.hide()
                }
            } else {
                Button("Sign in with Google") {
                    authService.signIn()
                }
            }
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .onChange(of: authService.isSignedIn) { _, signedIn in
            if signedIn {
                startMonitoring()
            }
        }
        .onAppear {
            if authService.isSignedIn {
                startMonitoring()
            }
        }
    }

    private func startMonitoring() {
        let calendar = GoogleCalendarService(authService: authService)
        let meetingMonitor = MeetingMonitor(calendarService: calendar, authService: authService)

        meetingMonitor.onThresholdCrossed = { event, minutes in
            if soundEnabled {
                SoundManager.playForThreshold(minutes: minutes)
            }
        }

        calendarService = calendar
        monitor = meetingMonitor

        meetingMonitor.start()

        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            updateNotchWidget(monitor: meetingMonitor)
        }
    }

    private func updateNotchWidget(monitor: MeetingMonitor) {
        switch monitor.state {
        case .approaching(let event), .soon(let event), .imminent(let event), .started(let event):
            let view = NotchWidgetView(
                meetingTitle: event.title,
                countdownText: monitor.countdownText,
                state: monitor.state
            )
            notchWindow.show(with: view)
        case .idle:
            if notchWindow.isVisible {
                notchWindow.hide()
            }
        }
    }
}
```

- [ ] **Step 2: Build to verify**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug build 2>&1 | tail -5`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add meeting-reminder/meeting-reminder/meeting-reminder/meeting_reminderApp.swift
git commit -m "feat: wire up app entry point with menu bar, monitor, and notch widget"
```

---

### Task 10: Google Cloud OAuth Credentials Setup Guide

**Files:**
- Create: `meeting-reminder/meeting-reminder/SETUP.md`

- [ ] **Step 1: Create setup instructions**

Create `meeting-reminder/meeting-reminder/SETUP.md`:

```markdown
# Google Calendar API Setup

## 1. Create Google Cloud Project

1. Go to https://console.cloud.google.com/
2. Create a new project (e.g., "Meeting Reminder")
3. Enable the **Google Calendar API** in APIs & Services > Library

## 2. Create OAuth 2.0 Credentials

1. Go to APIs & Services > Credentials
2. Click "Create Credentials" > "OAuth client ID"
3. Application type: **macOS** (or "Desktop app" if macOS isn't listed)
4. Name: "Meeting Reminder"
5. Click Create
6. Copy the **Client ID** and **Client Secret**

## 3. Configure OAuth Consent Screen

1. Go to APIs & Services > OAuth consent screen
2. Choose "External" user type
3. Fill in app name: "Meeting Reminder"
4. Add your email as a test user
5. Add scope: `https://www.googleapis.com/auth/calendar.readonly`

## 4. Add Credentials to the App

Open `meeting-reminder/GoogleAuthService.swift` and replace:

```swift
private let clientID = "YOUR_CLIENT_ID"
private let clientSecret = "YOUR_CLIENT_SECRET"
```

With your actual credentials from step 2.

## 5. Build and Run

Open `meeting-reminder.xcodeproj` in Xcode, select the "meeting-reminder" scheme, and run.
```

- [ ] **Step 2: Commit**

```bash
git add meeting-reminder/meeting-reminder/SETUP.md
git commit -m "docs: add Google Cloud OAuth setup instructions"
```

---

### Task 11: Final Integration Test

- [ ] **Step 1: Full clean build**

Run: `xcodebuild -project meeting-reminder/meeting-reminder/meeting-reminder.xcodeproj -scheme meeting-reminder -configuration Debug clean build 2>&1 | tail -10`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 2: Verify all files are committed**

Run: `cd meeting-reminder/meeting-reminder && git status`

Expected: working tree clean

- [ ] **Step 3: Manual smoke test checklist**

Run the app from Xcode and verify:
1. App does NOT appear in the Dock (LSUIElement working)
2. Calendar icon appears in the menu bar
3. Clicking the icon shows the dropdown with "Sign in with Google"
4. Clicking "Sign in with Google" opens a browser OAuth flow (requires valid credentials in GoogleAuthService.swift)
5. After sign-in, dropdown shows next meeting or "No upcoming meetings"
6. When a meeting is within 15 minutes, notch widget slides down
7. Glass sound plays at 5 min, Ping plays twice at 1 min
8. Widget shows pulsing red countdown under 1 min
9. Widget hides 2 minutes after meeting start time
