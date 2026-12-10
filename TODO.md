# TODO

Pending tasks and features for WunderMail.

## In Progress

## Pending

### Bug Fixes

### UI Changes
- [ ] Replace the preview popover with an inline preview that expands vertically in the feed on click (double-click still opens a window)
- [ ] Add a list of pre-made feed templates to help users get started (in the add feed UI)

### New Features
- [ ] Per-column AI prompt via ACP (Claude Code and Codex, like wunderchat pro). Agent gets no column emails as context; it calls app tools (e.g. fetch last N emails of this column)

### New Features (Need Clarification)
- [ ] **Stacking emails concept** - ASK USER FOR DETAILS
- [ ] **Add quick note to an email** - ASK USER FOR DETAILS

## Completed
- [x] Full code review of everything written so far; fix major issues
- [x] A thread split across two columns shows in full in both columns
- [x] Sync older mail that has no Gmail category (page the catch-all query instead of stopping at 50)
- [x] Archived emails look grey
- [x] Sent emails show a "sent" symbol
- [x] Replies to a sent email stack in the sent email's thread instead of showing as standalone emails
- [x] Deleted emails stay visible, crossed out
- [x] New (unread) emails are bold; read emails still in the inbox use the default style
- [x] After clicking an email, a two-finger swipe left archives it and a swipe right deletes it
- [x] Each category column shows all of that category's mail: received, sent and archived
- [x] Dragging a thread of emails to a feed does not associate ALL emails in the thread to the target feed (only the visible one)
- [x] Email preview popover should display on the side and point to the selected email (currently mispositioned)
- [x] Email preview popover should appear on hover instead of single click (must work with expanded threads too)
- [x] Remove the left sidebar (navigation)
- [x] Remove the top bar with filter buttons ("Primary", "Promotions", etc.). Check "New logic for categories without filter buttons"
- [x] Move "Add Feed" button to the top bar
- [x] Check Gmail API docs: if Gmail provides category labels by default (Primary, Social, Promotions, Updates, Forums), create feeds automatically named after each category
- [x] If Gmail doesn't provide categories, place all mail in "All Mail" feed as it is now
- [x] Remove the on-hover email preview; show the preview popover only on click
