# WunderMail - Architecture & Design Documentation

This document provides deep technical documentation of WunderMail's architecture, design decisions, and implementation rationale.

## Table of Contents

1. [Workflow Rules](#workflow-rules)
2. [Project Structure](#project-structure)
3. [Architecture Overview](#architecture-overview)
4. [Data Layer](#data-layer)
5. [Service Layer](#service-layer)
6. [Presentation Layer](#presentation-layer)
7. [Design Decisions](#design-decisions)
8. [Platform Considerations](#platform-considerations)

---

## Workflow Rules

### Task Tracking

When the user provides one or more tasks to be done, **always add them to `TODO.md` first** before starting work or writing a plan. This ensures all tasks are tracked and nothing is forgotten.

The TODO.md file has three sections:
- **In Progress** - Tasks currently being worked on
- **Pending** - Tasks queued for future work
- **Completed** - Finished tasks (move here when done)

---

## Project Structure

```
WunderMail/
├── App/
│   ├── WunderMailApp.swift      # App entry point with window scenes
│   └── AppState.swift           # Global app state and Gmail operations
├── Models/
│   ├── Email.swift              # Email SwiftData model
│   ├── EmailThread.swift        # Thread grouping model
│   ├── Feed.swift               # Custom feed model
│   ├── Account.swift            # User account model
│   └── Attachment.swift         # Email attachment model
├── Services/
│   ├── Gmail/
│   │   ├── GmailService.swift       # Gmail API actor with rate limiting
│   │   ├── GmailAuthenticator.swift # OAuth2 authentication
│   │   ├── GmailMessageParser.swift # Parse API responses
│   │   ├── GmailAPITypes.swift      # API response types
│   │   └── GmailError.swift         # Error types
│   └── Keychain/
│       └── KeychainManager.swift    # Secure token storage
├── Views/
│   ├── Main/
│   │   ├── MainContentView.swift    # Root authenticated view
│   │   ├── FeedColumnsView.swift    # Horizontal scroll of feeds
│   │   ├── FeedColumnView.swift     # Single feed column
│   │   └── SignInView.swift         # Sign in UI
│   ├── Email/
│   │   ├── EmailRowView.swift       # Email list row
│   │   ├── EmailDetailView.swift    # Email content view
│   │   ├── EmailDetailWindowView.swift # Separate window wrapper
│   │   ├── EmailPreviewPopover.swift # Click-to-preview popover modifier
│   │   └── ThreadStackView.swift    # Stacked thread display
│   ├── Compose/
│   │   ├── ComposeWindowView.swift  # Email composition
│   │   └── RecipientFieldView.swift # Recipient input with chips
│   ├── Feed/
│   │   └── FeedHeaderView.swift     # Feed column header
│   ├── Toolbar/
│   │   └── MainToolbarContent.swift # Toolbar actions
│   └── Components/
│       ├── StarIndicator.swift      # Star toggle button
│       ├── TOBadge.swift            # "TO" recipient badge
│       ├── SwipeToArchiveOrDelete.swift # Trackpad swipe to archive/delete
│       └── ThreadCountBadge.swift   # Thread message count
├── Utilities/
│   ├── EmailTransferable.swift      # Drag and drop data
│   └── Extensions/
│       ├── Date+Extensions.swift    # Date formatting
│       └── Color+Extensions.swift   # Hex color support
└── Resources/
    └── Assets.xcassets              # App icons and colors
```

### Directory Rationale

**App/** - Contains application-level concerns. `WunderMailApp.swift` defines the app's scene structure (windows, settings), while `AppState.swift` serves as the central coordinator for business logic. This separation keeps the app entry point thin and focused on SwiftUI lifecycle.

**Models/** - Pure SwiftData models with no business logic. Each model is a single file for clarity. Relationships are defined here but operations on them happen in `AppState`.

**Services/** - Isolated from UI concerns. The Gmail/ subdirectory groups all Gmail-related code, making it easy to swap for a different email provider. Keychain/ is separate because it's a system service, not Gmail-specific.

**Views/** - Organized by feature (Main, Email, Compose, Feed) rather than by component type. This makes it easier to understand what views belong together and supports potential future modularization.

**Utilities/** - Cross-cutting concerns that don't fit elsewhere. Extensions are in a subdirectory to keep the utilities folder clean.

---

## Architecture Overview

WunderMail follows a **unidirectional data flow** pattern with clear separation between layers:

```
┌─────────────────────────────────────────────────────────────┐
│                      Presentation Layer                      │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐    │
│  │  Views   │  │ToolbarContent│ │Components│  │  Sheets  │    │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘    │
│       │             │             │             │            │
│       └─────────────┴──────┬──────┴─────────────┘            │
│                            │                                  │
│                            ▼                                  │
│                    ┌──────────────┐                          │
│                    │   AppState   │ ← @Observable            │
│                    │  (Coordinator)│                          │
│                    └──────┬───────┘                          │
└───────────────────────────│──────────────────────────────────┘
                            │
┌───────────────────────────│──────────────────────────────────┐
│                     Service Layer                            │
│                            │                                  │
│            ┌───────────────┼───────────────┐                 │
│            ▼               ▼               ▼                 │
│    ┌──────────────┐ ┌──────────────┐ ┌──────────────┐       │
│    │GmailService  │ │GmailAuthenticator│ │KeychainManager│       │
│    │   (actor)    │ │   (actor)    │ │  (singleton) │       │
│    └──────────────┘ └──────────────┘ └──────────────┘       │
│                                                              │
└──────────────────────────────────────────────────────────────┘
                            │
┌───────────────────────────│──────────────────────────────────┐
│                      Data Layer                              │
│                            │                                  │
│                            ▼                                  │
│                    ┌──────────────┐                          │
│                    │  SwiftData   │                          │
│                    │ModelContainer│                          │
│                    └──────────────┘                          │
│                            │                                  │
│     ┌──────────┬──────────┼──────────┬──────────┐           │
│     ▼          ▼          ▼          ▼          ▼           │
│  ┌─────┐  ┌────────┐  ┌──────┐  ┌───────┐  ┌──────────┐    │
│  │Email│  │EmailThread│  │ Feed │  │Account│  │Attachment│    │
│  └─────┘  └────────┘  └──────┘  └───────┘  └──────────┘    │
│                                                              │
└──────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **User Action** → View captures interaction (tap, drag, keyboard)
2. **View** → Calls method on `AppState` (via `@EnvironmentObject`)
3. **AppState** → Coordinates with services (Gmail API, Keychain)
4. **Services** → Perform network/system operations
5. **AppState** → Updates SwiftData models via `ModelContext`
6. **SwiftData** → Triggers view updates via `@Query`

This unidirectional flow makes debugging straightforward—you can trace any state change from user action to model update.

---

## Data Layer

### SwiftData Models

**Why SwiftData over Core Data?**
- Native Swift syntax with `@Model` macro
- Automatic CloudKit sync capability (future feature)
- Better integration with SwiftUI's `@Query` for reactive updates
- Simpler relationship definitions

### Model Relationships

```
┌─────────────┐       ┌─────────────┐
│   Account   │       │    Feed     │
└─────────────┘       └──────┬──────┘
                             │ 1:many
                             ▼
┌─────────────┐       ┌─────────────┐       ┌─────────────┐
│ EmailThread │◄──────│    Email    │──────►│ Attachment  │
└─────────────┘ 1:many└─────────────┘ 1:many└─────────────┘
```

**Email** is the central model:
- Has optional relationship to `EmailThread` (grouped conversations)
- Has optional relationship to `Feed` (user organization)
- Has many `Attachment` records (cascade delete)

**EmailThread** exists to support Gmail's native threading:
- Gmail API provides `threadId` on every message
- Messages with the same `threadId` belong to the same conversation
- The model tracks `messageCount` and `lastMessageDate` for display

**Feed** represents user-created organizational columns:
- Emails can belong to zero or one feed (exclusive assignment)
- `isDefault` flag marks the "All Mail" feed that cannot be deleted
- `gmailCategoryLabel` marks feeds created automatically from a Gmail category

### Key Design Choice: Local-First with Sync

Emails are stored locally in SwiftData, not fetched on-demand. This provides:
- Offline access to previously synced emails
- Instant UI updates (no network latency for browsing)
- Reduced API calls (Gmail has quotas)

Trade-offs:
- Initial sync required before emails appear
- Storage grows with email count
- Sync conflicts possible (handled by Gmail as source of truth)

---

## Service Layer

### GmailService (Actor)

**Why an Actor?**
```swift
actor GmailService {
    private var requestTimestamps: [Date] = []
    // ...
}
```

The Gmail API has rate limits. Using an `actor` ensures:
- Thread-safe access to `requestTimestamps` for rate limiting
- Serialized API calls prevent race conditions
- No need for manual locking/synchronization

**Rate Limiting Implementation:**
```swift
private func enforceRateLimit() async throws {
    let now = Date()
    requestTimestamps = requestTimestamps.filter { now.timeIntervalSince($0) < 1.0 }

    if requestTimestamps.count >= maxRequestsPerSecond {
        if let oldest = requestTimestamps.first {
            let waitTime = 1.0 - now.timeIntervalSince(oldest)
            if waitTime > 0 {
                try await Task.sleep(nanoseconds: UInt64(waitTime * 1_000_000_000))
            }
        }
    }
    requestTimestamps.append(Date())
}
```

This sliding window approach:
- Keeps track of requests in the last second
- Automatically throttles when approaching the limit
- Uses cooperative async/await instead of blocking

### GmailAuthenticator (Actor)

**Why ASWebAuthenticationSession?**
- System-provided OAuth flow with secure browser context
- Handles redirect URI automatically
- No need to embed a WebView (security best practice)
- Works on both macOS and iOS

**PKCE (Proof Key for Code Exchange):**
```swift
let codeVerifier = generateCodeVerifier()
let codeChallenge = generateCodeChallenge(from: codeVerifier)
```

PKCE prevents authorization code interception attacks:
1. Client generates random `code_verifier`
2. Client sends SHA256 hash (`code_challenge`) with auth request
3. Client sends original `code_verifier` with token request
4. Server verifies hash matches

This is required for public clients (mobile/desktop apps) that can't securely store a client secret.

### KeychainManager (Singleton)

**Why Keychain over UserDefaults?**
- Encrypted storage (UserDefaults is plaintext)
- Survives app reinstalls (with proper entitlements)
- Protected by device passcode/biometrics
- Required for storing OAuth tokens securely

**Why Singleton?**
```swift
final class KeychainManager {
    static let shared = KeychainManager()
    private init() {}
}
```

Keychain access doesn't benefit from multiple instances. A singleton:
- Ensures consistent key naming
- Simplifies access from anywhere in the app
- Matches the system's own Keychain API pattern

---

## Presentation Layer

### AppState as Coordinator

**Why @Observable (not @StateObject)?**
```swift
@MainActor
final class AppState: ObservableObject {
    @Published var isAuthenticated = false
    // ...
}
```

`AppState` is marked `@MainActor` because:
- All UI updates must happen on the main thread
- SwiftUI views access it frequently
- Prevents accidental background thread UI updates

It uses `@Published` properties so SwiftUI can observe changes and update views automatically.

**Responsibilities:**
1. **Authentication coordination** - Check status, sign in/out
2. **Email operations** - Star, archive, delete, send (calls Gmail API + updates SwiftData)
3. **Error handling** - Surfaces errors to UI via `errorMessage`
4. **Loading state** - Tracks `isLoading` for progress indicators

### View Hierarchy

```
WunderMailApp
├── WindowGroup (Main)
│   └── MainContentView
│       ├── SignInView (if not authenticated)
│       └── NavigationStack (if authenticated, toolbar holds Add Feed)
│           └── FeedColumnsView
│               └── HStack of FeedColumnView
│                   ├── FeedHeaderView
│                   └── LazyVStack of EmailRowView/ThreadStackView
│                       (click shows EmailDetailView in a popover)
├── WindowGroup (Email Detail) - macOS only
│   └── EmailDetailWindowView
│       └── EmailDetailView
├── WindowGroup (Compose) - macOS only
│   └── ComposeWindowView
│       └── RecipientFieldView (multiple)
└── Settings
    └── SettingsView
```

### Multi-Column Feed Layout

**Why horizontal ScrollView instead of NavigationSplitView?**

Traditional email clients show one list at a time. WunderMail's multi-column approach:
- Shows multiple feeds simultaneously (like Trello/Kanban)
- Enables drag-and-drop between visible feeds
- Provides overview of all email categories at once

Implementation:
```swift
ScrollView(.horizontal, showsIndicators: true) {
    HStack(alignment: .top, spacing: 0) {
        ForEach(feeds) { feed in
            FeedColumnView(feed: feed, ...)
                .frame(width: columnWidth)
            Divider()
        }
        addFeedButton
    }
}
```

Each column is a fixed width (350pt) for consistent layout. The horizontal scroll allows any number of feeds without crowding.

### Thread Stack Visualization

**The Problem:** Gmail groups emails into threads (conversations). How do we show this visually?

**The Solution:** A stacked card effect with expand/collapse:
```swift
ZStack(alignment: .top) {
    // Shadow cards behind
    ForEach(0..<min(maxVisibleStack - 1, thread.messageCount - 1), id: \.self) { index in
        RoundedRectangle(cornerRadius: 4)
            .offset(y: -CGFloat(index) * stackOffset)
            .padding(.horizontal, CGFloat(index + 1) * 4)
    }
    // Top email
    EmailRowView(email: latestEmail, ...)
}
```

Visual result:
```
┌────────────────────────────┐
│ Latest email in thread     │ ← Fully visible
├────────────────────────────┤
│░░░░░░░░░░░░░░░░░░░░░░░░░░░░│ ← Offset shadow
└────────────────────────────┘
  └──────────────────────────┘ ← Second shadow (smaller)
```

Double-click expands to show all emails in the thread.

---

## Design Decisions

### 1. Direct Gmail API vs. IMAP

**Choice:** Gmail REST API

**Rationale:**
- Native thread support (IMAP doesn't have threading)
- Label-based organization (IMAP uses folders)
- Better rate limiting and quotas
- Official Google support and documentation
- Push notifications possible (future feature)

**Trade-off:** Only works with Gmail (not other email providers)

### 2. Single Feed Membership

**Choice:** An email belongs to exactly one feed (or none)

**Rationale:**
- Simple mental model (email is "in" a place)
- Clear drag-and-drop behavior
- Matches physical mail metaphor

**Alternative considered:** Tags (email in multiple feeds)
- More flexible but harder to visualize
- Drag-and-drop becomes "copy" not "move"
- UI complexity increases significantly

### 3. One Feed Per Gmail Category

**Choice:** Gmail categories (Primary, Social, Promotions, Updates, Forums) become feeds, created automatically on sync

**Rationale:**
- Gmail exposes its inbox tabs as `CATEGORY_*` system labels (Primary is `CATEGORY_PERSONAL`)
- A category feed is created the first time an email with that label arrives, so accounts with categories turned off keep everything in "All Mail"
- Only emails still in "All Mail" are sorted; emails the user dragged elsewhere stay put
- Deleting a category feed is remembered (UserDefaults `dismissedCategoryFeeds`) so sync doesn't recreate it
- Each column holds all of its category's mail, not just the inbox. Sync runs one `messages.list` per category with no `INBOX` filter (so archived mail comes too), one for `SENT`, one for `TRASH`, and the unfiltered list paged (up to 10 pages) until it has found 50 messages the other queries missed, which picks up mail with no category
- Gmail never puts category labels on mail you send, so a sent message takes the category of the other messages in its thread. A conversation you started that has no replies yet goes to Primary (only if the account uses categories)
- New mail whose conversation already sits in a feed (other than "All Mail") joins that feed, so a reply stacks with the email it answers even if Gmail categorized it differently, or the user dragged the thread elsewhere
- Trashed mail is synced too (one extra `TRASH` query) and stays in its column, crossed out. Archiving and deleting update the email's local labels instead of removing it
- A thread can still end up split across columns. Each column groups only its own emails (`FeedThreadGroup`), so it stacks, counts and swipes just its share; the shared `EmailThread` is never used for display

### 4. Offline-First with Manual Sync

**Choice:** Emails stored locally, synced on demand (not real-time)

**Rationale:**
- Simpler implementation (no push notification infrastructure)
- Works offline
- User controls when sync happens
- Reduces battery/data usage

**Future enhancement:** Background refresh with push notifications

### 5. Separate Windows (macOS)

**Choice:** Double-click opens email in new window

**Rationale:**
- Native macOS behavior (Finder, Mail.app)
- Allows comparing multiple emails
- Compose window can stay open while browsing
- Multi-monitor workflows

**Implementation:**
```swift
WindowGroup("Email", for: String.self) { $emailId in
    if let emailId {
        EmailDetailWindowView(emailId: emailId)
    }
}
```

Uses SwiftUI's `openWindow(value:)` to pass the email ID to a new window instance.

### 6. Email Row States

| State | How it's detected | Look |
|-------|-------------------|------|
| New | `UNREAD` label (`isRead == false`) | Bold sender and subject |
| Read, in inbox | `INBOX` label | Default style |
| Archived | no `INBOX`, not `SENT`/`TRASH`/`DRAFT` | Grey |
| Deleted | `TRASH` label | Grey and crossed out |
| Sent | `SENT` label | Paper plane icon before the sender |

**Swipe actions (macOS):** after clicking an email, a two-finger trackpad swipe left archives it and a swipe right deletes it (a collapsed thread stack acts on the whole thread). Rows are in a `LazyVStack` and `.draggable`, so neither `.swipeActions` (List only) nor a mouse drag works. `SwipeToArchiveOrDelete.swift` watches trackpad scroll-wheel phases over the selected row with a local `NSEvent` monitor, claims a gesture only once it is clearly horizontal, and swallows it so the feed columns don't scroll sideways.

---

## Platform Considerations

### macOS vs. iOS Differences

| Feature | macOS | iOS |
|---------|-------|-----|
| Window model | Multiple windows | Single window with navigation |
| Email detail | Separate window | Navigation push |
| Quick Look | Space bar overlay | Not implemented |
| Toolbar | Full toolbar with icons | Compact toolbar |
| Keyboard shortcuts | Full support | Limited |

### Conditional Compilation

```swift
#if os(macOS)
WindowGroup("Email", for: String.self) { ... }
#endif
```

Used for:
- Additional window scenes (macOS only)
- Platform-specific toolbar layouts
- HTMLView implementation (NSViewRepresentable vs UIViewRepresentable)

### Shared Code Maximization

Despite platform differences, ~90% of code is shared:
- All models
- All services
- Core view components
- Business logic in AppState

Only view wrappers and platform-specific features differ.

---

## Future Considerations

### Potential Enhancements

1. **Push Notifications** - Gmail supports push via Google Cloud Pub/Sub
2. **CloudKit Sync** - SwiftData supports CloudKit for cross-device sync
3. **Offline Compose** - Queue messages when offline, send when connected
4. **Search** - Full-text search using Gmail's search API
5. **Multiple Accounts** - Support for multiple Gmail accounts
6. **Rich Text Compose** - HTML formatting in compose view

### Known Limitations

1. **Gmail Only** - Architecture assumes Gmail API
2. **Manual Sync** - No real-time email arrival notifications
3. **No Attachments Download** - Attachment viewing not implemented
4. **No Draft Sync** - Drafts are local only

---

## Code Conventions

### Naming

- **Views**: Suffix with `View` (e.g., `EmailRowView`)
- **Window wrappers**: Suffix with `WindowView` (e.g., `EmailDetailWindowView`)
- **SwiftData models**: No suffix, noun (e.g., `Email`, `Feed`)
- **Services**: Suffix with service type (e.g., `GmailService`, `KeychainManager`)

### File Organization

- One type per file (except small related types)
- Extensions in `Extensions/` directory
- Platform-specific code uses `#if os()` in same file

### Error Handling

- Services throw typed errors (`GmailError`, `KeychainError`)
- AppState catches and surfaces via `errorMessage: String?`
- Views show alerts when `errorMessage` is non-nil

---

## Debugging

### NSLog Debug Statements

WunderMail uses `NSLog` statements with emoji prefixes for debugging. These are conditionally compiled and only appear in DEBUG builds.

**Emoji Prefix Conventions:**
| Emoji | Meaning |
|-------|---------|
| 📧 | Email operations |
| 📬 | Inbox/feed operations |
| 🔍 | Search/query operations |
| 📥 | Fetch/download operations |
| ✅ | Success/completion |
| ❌ | Error/failure |

**Example:**
```swift
#if DEBUG
NSLog("📥 Fetching message: \(messageId)")
#endif
```

### Viewing Logs

**Console.app (Recommended):**
1. Open Console.app
2. Select your Mac or connected device
3. Filter by process: `wundermail`
4. Look for NSLog messages with emoji prefixes

**Terminal:**
```bash
# Stream logs in real-time
log stream --predicate 'process == "wundermail"' --level debug

# View recent logs
log show --predicate 'process == "wundermail"' --last 5m
```

### Debug Build Configuration

Debug-specific code is wrapped in `#if DEBUG` blocks:
- NSLog debug statements
- Mock API endpoint configuration (localhost)
- Additional validation checks

---

## UI Automation with osascript (Experimental)

WunderMail can be controlled via AppleScript/osascript for automated testing. This approach is **experimental** - coordinate mapping between UI elements and screen positions can be unreliable.

### Prerequisites

1. **Accessibility permissions**: System Preferences > Privacy & Security > Accessibility > Enable for Terminal
2. **cliclick** (optional, for mouse operations): `brew install cliclick`

### Basic Operations

**Launch the app:**
```bash
open "/path/to/DerivedData/.../Debug/wundermail.app"
```

**Check if running:**
```bash
osascript -e 'tell application "System Events" to get name of every process whose background only is false'
```

**Get UI hierarchy:**
```bash
osascript -e '
tell application "System Events"
    tell process "wundermail"
        get entire contents of window 1
    end tell
end tell
'
```

**Click on a UI element:**
```bash
osascript -e '
tell application "System Events"
    tell process "wundermail"
        click static text "Mom" of UI element 1 of scroll area 1 of scroll area 1 of group 2 of splitter group 1 of group 1 of window 1
    end tell
end tell
'
```

**Get element position:**
```bash
osascript -e '
tell application "System Events"
    tell process "wundermail"
        set el to static text "Mom" of UI element 1 of scroll area 1 of scroll area 1 of group 2 of splitter group 1 of group 1 of window 1
        return {position of el, size of el}
    end tell
end tell
'
```

**Keyboard navigation:**
```bash
osascript -e '
tell application "System Events"
    tell process "wundermail"
        set frontmost to true
        key code 125 -- down arrow
    end tell
end tell
'
```

### Taking Screenshots

```bash
# Full screen with app in front
osascript -e 'tell application "wundermail" to activate'
sleep 0.3
screencapture -x /tmp/screenshot.png
```

### Drag and Drop (using cliclick)

```bash
# Install cliclick first: brew install cliclick

# Drag from (x1,y1) to (x2,y2)
cliclick dd:300,500 du:600,500

# Slow drag with delay between moves
cliclick -e 100 dd:300,500 m:400,500 m:500,500 du:600,500
```

### Known Limitations

1. **Coordinate mapping is unreliable**: Screen coordinates from `position of` may not match actual clickable areas
2. **Double-click is tricky**: Two rapid `click` commands may not register as double-click
3. **Drag-and-drop across SwiftUI views**: May not trigger proper drop handlers
4. **Window focus**: Operations may accidentally target other windows if coordinates are off

### Troubleshooting

- Always call `tell application "wundermail" to activate` before operations
- Use `get entire contents of window 1` to explore the UI hierarchy
- Take screenshots to verify the current window state
- Add `delay 0.3` between operations for reliability

---

## Custom UTI: com.wundermail.email

WunderMail defines a custom Uniform Type Identifier (UTI) for drag-and-drop operations between feed columns.

### Purpose

The `com.wundermail.email` UTI is used by `EmailTransferable` (in `Utilities/EmailTransferable.swift`) to enable dragging emails between feeds. When an email is dragged, it's encoded as this custom type so the drop target knows how to handle it.

### Implementation

**EmailTransferable.swift:**
```swift
extension UTType {
    static var emailTransferable: UTType {
        UTType(exportedAs: "com.wundermail.email")
    }
}

struct EmailTransferable: Transferable, Codable {
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .emailTransferable)
    }
}
```

**Info.plist Declaration (required):**
```xml
<key>UTExportedTypeDeclarations</key>
<array>
    <dict>
        <key>UTTypeIdentifier</key>
        <string>com.wundermail.email</string>
        <key>UTTypeDescription</key>
        <string>WunderMail Email</string>
        <key>UTTypeConformsTo</key>
        <array>
            <string>public.data</string>
        </array>
        <key>UTTypeTagSpecification</key>
        <dict/>
    </dict>
</array>
```

### Why Info.plist Declaration is Required

When using `UTType(exportedAs:)`, the system expects the UTI to be declared in the app's Info.plist. Without this declaration, you'll see console warnings like:

```
Type "com.wundermail.email" was expected to be declared and exported in the Info.plist
```

The declaration tells the system:
- **UTTypeIdentifier**: The unique identifier for this type
- **UTTypeDescription**: Human-readable description
- **UTTypeConformsTo**: Parent type hierarchy (`public.data` means it's generic binary data)
- **UTTypeTagSpecification**: File extensions/MIME types (empty for internal-only types)
