# WunderMail

A beautiful multi-platform Gmail client for macOS, iOS, and iPadOS.

## Features

- **Multi-Column Feed Layout**: Organize emails into custom feeds with horizontal scrolling columns
- **Thread Grouping**: Emails in the same conversation stack together with visual indicators
- **Drag and Drop**: Move emails between feeds with intuitive drag and drop
- **Gmail Categories**: Filter by Primary, Promotions, Social, and Updates
- **Quick Look**: Press Space to preview emails without opening
- **Separate Windows**: Double-click to open emails in their own window (macOS)
- **Rich Compose**: Full-featured email composition with recipient chips

## Requirements

- macOS 15+ / iOS 18+ / iPadOS 18+
- Xcode 16+
- Google Cloud Console project with Gmail API enabled

## Setup

### 1. Create Xcode Project

Open Xcode and create a new project:

1. File → New → Project
2. Select "Multiplatform" → "App"
3. Product Name: `WunderMail`
4. Organization Identifier: `com.wundermail`
5. Interface: SwiftUI
6. Storage: SwiftData

Then copy all the Swift files from this folder structure into the Xcode project.

### 2. Configure Google Cloud Console

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Enable the Gmail API:
   - APIs & Services → Library → Search "Gmail API" → Enable
4. Configure OAuth Consent Screen:
   - APIs & Services → OAuth consent screen
   - Choose "External" or "Internal"
   - Add scopes: `https://mail.google.com/`
5. Create OAuth 2.0 Credentials:
   - APIs & Services → Credentials → Create Credentials → OAuth client ID
   - Application type: iOS
   - Bundle ID: `com.wundermail.app`
   - Download the credentials

### 3. Update Client ID

Open `WunderMail/Services/Gmail/GmailAuthenticator.swift` and replace:

```swift
private let clientId = "YOUR_CLIENT_ID.apps.googleusercontent.com"
```

with your actual OAuth client ID from Google Cloud Console.

### 4. Configure URL Scheme

In Xcode:
1. Select your project
2. Select your target
3. Go to Info tab
4. Add URL Types:
   - Identifier: `com.wundermail.app`
   - URL Schemes: `com.wundermail.app`

### 5. Configure Entitlements

Ensure the following entitlements are set:
- App Sandbox: YES
- Network Client: YES
- Keychain Access Groups: `$(AppIdentifierPrefix)com.wundermail.app`

## Usage

### Sign In
1. Launch the app
2. Click "Sign in with Google"
3. Authorize access to Gmail

### Managing Feeds
- Click "+" to create a new feed
- Double-click a feed header to rename it
- Drag emails between feeds to organize

### Email Actions
- **Star**: Click the star icon
- **Archive**: Select email → Click Archive in toolbar
- **Delete**: Select email → Click Delete in toolbar
- **Reply/Forward**: Use toolbar buttons or keyboard shortcuts

### Keyboard Shortcuts (macOS)
- `⌘N`: New message
- `⌘R`: Reply
- `⇧⌘R`: Reply All
- `⇧⌘F`: Forward
- `Space`: Quick Look preview
- `⇧⌘G`: Get Mail

## Documentation

For detailed architecture documentation, design decisions, and code explanations, see [claude.md](claude.md).

## License

MIT License
