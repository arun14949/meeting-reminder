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
