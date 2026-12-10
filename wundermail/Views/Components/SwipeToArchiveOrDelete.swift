import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Lets the user swipe a clicked (selected) email with two fingers on the trackpad:
/// swipe left to archive, swipe right to delete.
///
/// Rows live in a `LazyVStack` and are `.draggable` for moving between feeds, so a
/// mouse drag can't double as a swipe, and `.swipeActions` only works inside `List`.
/// Instead, while the row is selected, it listens for horizontal trackpad scroll
/// gestures over itself and keeps them from scrolling the feed columns sideways.
struct SwipeToArchiveOrDeleteModifier: ViewModifier {
    let isEnabled: Bool
    let onArchive: () -> Void
    let onDelete: () -> Void

    /// How far the row has to travel before letting go triggers the action.
    private let threshold: CGFloat = 80
    private let maxTravel: CGFloat = 160

    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .background(offset == 0 ? Color.clear : Color(.textBackgroundColor))
            .offset(x: offset)
            .background { actionBackground }
            .clipped()
            #if os(macOS)
            .background {
                HorizontalTrackpadSwipe(
                    isEnabled: isEnabled,
                    onChanged: { travel in
                        offset = max(-maxTravel, min(maxTravel, travel))
                    },
                    onEnded: { travel in
                        if travel <= -threshold {
                            onArchive()
                        } else if travel >= threshold {
                            onDelete()
                        }
                        withAnimation(.spring(duration: 0.25)) {
                            offset = 0
                        }
                    }
                )
            }
            #endif
    }

    @ViewBuilder
    private var actionBackground: some View {
        if offset < 0 {
            actionLabel(title: "Archive", systemImage: "archivebox.fill", reached: -offset >= threshold)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .background(Color.blue.opacity(-offset >= threshold ? 1 : 0.6))
        } else if offset > 0 {
            actionLabel(title: "Delete", systemImage: "trash.fill", reached: offset >= threshold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(offset >= threshold ? 1 : 0.6))
        }
    }

    private func actionLabel(title: String, systemImage: String, reached: Bool) -> some View {
        Label(title, systemImage: systemImage)
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(.white)
            .scaleEffect(reached ? 1.15 : 1)
            .animation(.spring(duration: 0.2), value: reached)
            .padding(.horizontal, 24)
    }
}

extension View {
    /// While `isEnabled`, a two-finger trackpad swipe left runs `onArchive` and a swipe
    /// right runs `onDelete` (macOS).
    func swipeToArchiveOrDelete(
        isEnabled: Bool,
        onArchive: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) -> some View {
        modifier(SwipeToArchiveOrDeleteModifier(isEnabled: isEnabled, onArchive: onArchive, onDelete: onDelete))
    }
}

#if os(macOS)
/// Reports two-finger horizontal trackpad swipes that start over this view.
///
/// Trackpad swipes arrive as scroll-wheel events with phases. A gesture is claimed
/// only once it is clearly horizontal, so vertical scrolling of the column still works.
/// Claimed events, and the momentum that follows them, are swallowed so the
/// horizontal scroll view holding the feed columns doesn't move.
private struct HorizontalTrackpadSwipe: NSViewRepresentable {
    let isEnabled: Bool
    /// Finger travel so far in points: negative is left, positive is right.
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.setMonitoring(isEnabled)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.setMonitoring(false)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator {
        private enum State {
            case idle
            /// A gesture began over the view; not yet clear if it is horizontal.
            case undecided
            case swiping
        }

        var parent: HorizontalTrackpadSwipe
        weak var view: NSView?

        private var monitor: Any?
        private var state = State.idle
        private var travelX: CGFloat = 0
        private var travelY: CGFloat = 0
        private var swallowsMomentum = false

        /// Movement needed before deciding a gesture's direction.
        private let decisionDistance: CGFloat = 6

        init(parent: HorizontalTrackpadSwipe) {
            self.parent = parent
        }

        func setMonitoring(_ enabled: Bool) {
            if enabled, monitor == nil {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    guard let self else { return event }
                    return self.handle(event) ? nil : event
                }
            } else if !enabled, let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
                if state == .swiping {
                    parent.onEnded(0)
                }
                state = .idle
                swallowsMomentum = false
            }
        }

        /// Returns true when the event belongs to a swipe and must not scroll anything.
        private func handle(_ event: NSEvent) -> Bool {
            // Momentum scrolling after the fingers lift
            if !event.momentumPhase.isEmpty {
                let swallow = swallowsMomentum
                if event.momentumPhase.contains(.ended) || event.momentumPhase.contains(.cancelled) {
                    swallowsMomentum = false
                }
                return swallow
            }

            // Only trackpad gestures have phases and precise deltas
            guard event.hasPreciseScrollingDeltas, !event.phase.isEmpty else { return false }

            // With natural scrolling the deltas follow the fingers; otherwise they're reversed
            let fingerDX = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
            let fingerDY = event.scrollingDeltaY

            if event.phase.contains(.began) {
                swallowsMomentum = false
                travelX = 0
                travelY = 0
                state = isOverView(event) ? .undecided : .idle
                return false
            }

            if event.phase.contains(.changed) {
                switch state {
                case .idle:
                    return false
                case .undecided:
                    travelX += fingerDX
                    travelY += abs(fingerDY)
                    if abs(travelX) >= decisionDistance, abs(travelX) > travelY * 1.5 {
                        state = .swiping
                        parent.onChanged(travelX)
                        return true
                    }
                    if travelY >= decisionDistance {
                        state = .idle
                    }
                    return false
                case .swiping:
                    travelX += fingerDX
                    parent.onChanged(travelX)
                    return true
                }
            }

            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                if state == .swiping {
                    parent.onEnded(event.phase.contains(.cancelled) ? 0 : travelX)
                    swallowsMomentum = true
                }
                state = .idle
                // Let the end through so any scroll view that saw the start finishes cleanly
                return false
            }

            return state == .swiping
        }

        private func isOverView(_ event: NSEvent) -> Bool {
            guard let view, let window = view.window, event.window === window else { return false }
            let point = view.convert(event.locationInWindow, from: nil)
            return view.bounds.contains(point)
        }
    }
}
#endif
