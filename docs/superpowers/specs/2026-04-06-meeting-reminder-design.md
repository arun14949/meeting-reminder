# Meeting Reminder Countdown — Notch Widget for MacBook Pro

## Overview

A native macOS menu bar agent app that shows a countdown timer anchored to the MacBook Pro notch when a Google Calendar meeting is approaching. The widget is hidden when idle and slides into view at the 15-minute mark with gentle escalation — visual countdown and sound alerts — culminating in a pulsing 1-minute countdown.

## App Architecture

**App type:** macOS menu bar agent (`LSUIElement = true`). No dock icon, no main window.

### Core Components

1. **GoogleCalendarService** — OAuth 2.0 authentication via `GoogleSignIn-iOS` (macOS-compatible). Fetches upcoming events from the Google Calendar API. Adaptive polling: every 5 minutes when idle, every 60 seconds when a meeting is within 15 minutes.

2. **MeetingMonitor** — Consumes events from GoogleCalendarService, tracks time-to-next-meeting, emits state changes: `idle`, `approaching` (15 min), `soon` (5 min), `imminent` (1 min). Drives both the UI and sound alerts.

3. **NotchWidgetWindow** — Custom `NSPanel` positioned below the MacBook notch. Borderless, floating, non-activating. SwiftUI content view renders the countdown.

4. **SoundManager** — Plays macOS system sounds at defined thresholds. Tracks which thresholds have already fired per event to avoid repeats.

5. **App entry point** — `MenuBarExtra` with a calendar icon for settings and quit access. The notch widget is a separate managed window.

### Data Flow

```
GoogleCalendarService (adaptive polling)
    -> MeetingMonitor (computes countdown state)
        -> NotchWidgetWindow (shows/hides, displays countdown)
        -> SoundManager (plays sounds at thresholds)
```

## Google Calendar Integration

### OAuth 2.0

- Uses `GoogleSignIn` Swift package (`google/GoogleSignIn-iOS`)
- On first launch, opens browser for Google account authorization
- Scope: `calendar.readonly` only
- Refresh token stored in macOS Keychain

### Event Fetching

- Endpoint: `GET /calendars/primary/events`
- Query params: `timeMin=now`, `timeMax=now+24h`, `singleEvents=true`, `orderBy=startTime`
- Filters: only events with `dateTime` start (skips all-day events), only accepted events (skips declined)

### Adaptive Polling

- **Idle (no meeting within 30 min):** poll every 5 minutes
- **Active (meeting within 15 min):** poll every 60 seconds

### Credentials

- Requires Google Cloud project with OAuth 2.0 client ID (Desktop app type)
- Client ID and redirect URI bundled in `Info.plist`

## Notch Widget Window

### Window Configuration

- `NSPanel` with styles: `.borderless`, `.nonactivatingPanel`, `.hudWindow`
- `level: .floating` (stays above other windows)
- Background: dark translucent material (`.ultraThinMaterial`)
- Rounded corners on bottom-left and bottom-right only
- Size: ~280pt wide, ~60-80pt tall

### Positioning

- Detects notch dimensions via `NSScreen.main.auxiliaryTopLeftArea` / `auxiliaryTopRightArea`
- Centered horizontally at the notch, positioned just below the menu bar

### Show/Hide Behavior

- **Hidden** when no meeting is within 15 minutes
- **Slides down** with animation when a meeting enters the 15-minute window
- **Slides up and hides** after the meeting start time passes (or 2 minutes past start)

### Visual States

| Time Remaining | Display | Styling |
|---|---|---|
| 15-5 min | Meeting title + "in X min" | Muted text |
| 5-1 min | Meeting title + "in X min" | Yellow accent |
| < 1 min | Meeting title + live countdown "0:47" | Red accent, pulsing animation |

## Sound Alerts

| Time Remaining | System Sound | Behavior |
|---|---|---|
| 5 min | `Glass` | Single play |
| 1 min | `Ping` | Plays twice, 1 second gap |

- Uses `NSSound(named:)` for macOS built-in sounds
- Each threshold fires only once per meeting (tracked by event ID + threshold)
- Respects macOS Do Not Disturb — sounds suppressed when DND is active

## Menu Bar Extra & Settings

### Menu Bar Icon

- System image: `calendar.badge.clock`
- No badge or text — click target only

### Dropdown Menu

- **Next meeting:** title + time of next upcoming event
- **Sign in / Sign out:** Google account management
- **Preferences:**
  - Alert timing toggles (enable/disable 15 min, 5 min, 1 min thresholds)
  - Sound on/off
- **Quit**

### Storage

- `UserDefaults` for all preferences

## Tech Stack

- **Language:** Swift
- **UI Framework:** SwiftUI
- **Target:** macOS 14+ (Sonoma and later — required for `auxiliaryTopLeftArea` notch detection API)
- **Dependencies:**
  - `google/GoogleSignIn-iOS` (OAuth + token management)
  - `google/google-api-objectivec-client-for-rest` (Calendar API client, optional — can use raw URLSession)
- **Build:** Xcode project (already scaffolded)

## Out of Scope

- Multiple calendar support (only primary calendar)
- Meeting join links / auto-opening Zoom/Meet
- Calendar event creation or editing
- iOS / iPad version
- Non-notch Mac support
