import SwiftUI

/// Shows an email preview popover beside a row when the pointer rests on it.
///
/// The popover is attached to the row itself, so its arrow points at the email
/// being previewed. It opens after a short hover delay (so sweeping the pointer
/// across a column doesn't flash previews) and stays open while the pointer is
/// over either the row or the popover.
struct EmailHoverPreviewModifier: ViewModifier {
    let email: Email

    @State private var isPresented = false
    @State private var isHoveringRow = false
    @State private var isHoveringPopover = false
    @State private var pendingChange: Task<Void, Never>?

    private let openDelay: Duration = .milliseconds(500)
    private let closeDelay: Duration = .milliseconds(250)

    func body(content: Content) -> some View {
        content
            #if os(macOS)
            .onHover { hovering in
                isHoveringRow = hovering
                updatePresentation()
            }
            .popover(
                isPresented: $isPresented,
                attachmentAnchor: .rect(.bounds),
                arrowEdge: .trailing
            ) {
                EmailDetailView(email: email, marksAsReadOnAppear: false)
                    .frame(width: 400, height: 500)
                    .onHover { hovering in
                        isHoveringPopover = hovering
                        updatePresentation()
                    }
            }
            .onDisappear {
                pendingChange?.cancel()
                isPresented = false
            }
            #endif
    }

    private func updatePresentation() {
        let shouldShow = isHoveringRow || isHoveringPopover
        pendingChange?.cancel()
        guard shouldShow != isPresented else { return }

        let delay = shouldShow ? openDelay : closeDelay
        pendingChange = Task { @MainActor in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            isPresented = isHoveringRow || isHoveringPopover
        }
    }
}

extension View {
    /// Shows `email` in a popover beside this view while the pointer hovers it (macOS).
    func emailHoverPreview(_ email: Email) -> some View {
        modifier(EmailHoverPreviewModifier(email: email))
    }
}
