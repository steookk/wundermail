import SwiftUI

/// Selects an email on click and shows its preview in a popover beside the row.
///
/// The popover is attached to the row itself, so its arrow points at the email
/// that was clicked. Clicking outside the popover dismisses it.
struct EmailPreviewPopoverModifier: ViewModifier {
    let email: Email
    let onSelect: () -> Void

    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .onTapGesture {
                onSelect()
                #if os(macOS)
                isPresented = true
                #endif
            }
            #if os(macOS)
            .popover(
                isPresented: $isPresented,
                attachmentAnchor: .rect(.bounds),
                arrowEdge: .trailing
            ) {
                // Selecting the email already marks it read (see MainContentView)
                EmailDetailView(email: email, marksAsReadOnAppear: false)
                    .frame(width: 400, height: 500)
            }
            #endif
    }
}

extension View {
    /// On click, runs `onSelect` and shows `email` in a popover beside this view (macOS).
    func emailPreviewOnClick(_ email: Email, onSelect: @escaping () -> Void) -> some View {
        modifier(EmailPreviewPopoverModifier(email: email, onSelect: onSelect))
    }
}
