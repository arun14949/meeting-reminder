# Meeting Reminder

A lightweight macOS menu bar app that shows a countdown to your next Google Calendar meeting and lets you join with one click.

![macOS](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![License](https://img.shields.io/badge/license-MIT-green)

## Features

- Compact menu bar widget showing meeting icon + countdown timer
- Color-coded urgency: gray (15-5 min), yellow (5-1 min), red pill (< 1 min)
- Click to expand popover with meeting details and Join button
- Sound alerts at 5 min, 1 min, and a clock tick in the final seconds
- Google Calendar integration with automatic polling
- Secure OAuth token storage in macOS Keychain

## Prerequisites

- macOS 14+ (Sonoma or later)
- Xcode 15+
- A Google Cloud Console project with Calendar API enabled

## Setup

### 1. Create Google OAuth Credentials

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project (or use an existing one)
3. Enable the **Google Calendar API**
4. Go to **Credentials** > **Create Credentials** > **OAuth 2.0 Client ID**
5. Choose **Desktop app** as the application type
6. Note the **Client ID** and **Client Secret**

### 2. Configure the App

```bash
cd meeting-reminder
cp meeting-reminder/Config.example.plist meeting-reminder/Config.plist
```

Edit `meeting-reminder/Config.plist` and replace the placeholder values with your Google OAuth credentials:

```xml
<key>GOOGLE_CLIENT_ID</key>
<string>YOUR_CLIENT_ID.apps.googleusercontent.com</string>
<key>GOOGLE_CLIENT_SECRET</key>
<string>YOUR_CLIENT_SECRET</string>
```

### 3. Build & Run

Open `meeting-reminder.xcodeproj` in Xcode, select the `meeting-reminder` scheme, and hit Run.

On first launch, click the calendar icon in the menu bar and sign in with Google.

## How It Works

The app runs as a menu bar agent (no dock icon). It polls Google Calendar for upcoming events and drives a state machine:

| State | Trigger | Menu Bar | Sound |
|-------|---------|----------|-------|
| Idle | > 15 min to next meeting | Calendar icon only | — |
| Approaching | 15–5 min | Icon + "X min" | Glass chime at 5 min |
| Soon | 5–1 min | Icon + "X min" (yellow) | Ping at 1 min |
| Imminent | < 1 min | Red pill "0:SS" | Clock tick (last 2s) |
| Started | 0–2 min past | Red pill "Started" | Hero sound |

## License

MIT — see [LICENSE](LICENSE).
