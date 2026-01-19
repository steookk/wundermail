import SwiftUI

struct RecipientFieldView: View {
    let label: String
    @Binding var recipients: [String]
    let showExpandButton: Bool
    let onExpand: () -> Void

    @State private var inputText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 50, alignment: .trailing)

            // Recipient chips + input field
            FlowLayout(spacing: 4) {
                ForEach(recipients, id: \.self) { recipient in
                    RecipientChip(
                        email: recipient,
                        onRemove: {
                            recipients.removeAll { $0 == recipient }
                        }
                    )
                }

                TextField("", text: $inputText)
                    .textFieldStyle(.plain)
                    .frame(minWidth: 100)
                    .focused($isFocused)
                    .onSubmit {
                        addRecipient()
                    }
                    .onChange(of: inputText) { _, newValue in
                        // Handle comma/semicolon separated input
                        if newValue.contains(",") || newValue.contains(";") {
                            let parts = newValue.components(separatedBy: CharacterSet(charactersIn: ",;"))
                            for part in parts {
                                let trimmed = part.trimmingCharacters(in: .whitespaces)
                                if isValidEmail(trimmed) {
                                    recipients.append(trimmed)
                                }
                            }
                            inputText = ""
                        }
                    }
            }

            Spacer()

            if showExpandButton {
                Button {
                    onExpand()
                } label: {
                    Text("Cc/Bcc")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func addRecipient() {
        let trimmed = inputText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            recipients.append(trimmed)
            inputText = ""
        }
    }

    private func isValidEmail(_ string: String) -> Bool {
        // Basic email validation
        let emailRegex = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return string.range(of: emailRegex, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

struct RecipientChip: View {
    let email: String
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(email)
                .font(.caption)
                .lineLimit(1)

            Button {
                onRemove()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.accentColor.opacity(0.15))
        .clipShape(Capsule())
    }
}

// Simple flow layout for recipient chips
struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(subviews: subviews, proposal: proposal)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(subviews: subviews, proposal: proposal)

        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.positions[index].x, y: bounds.minY + result.positions[index].y), proposal: .unspecified)
        }
    }

    private func layout(subviews: Subviews, proposal: ProposedViewSize) -> (size: CGSize, positions: [CGPoint]) {
        var positions: [CGPoint] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxWidth: CGFloat = 0

        let maxX = proposal.width ?? .infinity

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if currentX + size.width > maxX && currentX > 0 {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }

            positions.append(CGPoint(x: currentX, y: currentY))

            lineHeight = max(lineHeight, size.height)
            currentX += size.width + spacing
            maxWidth = max(maxWidth, currentX)
        }

        return (CGSize(width: maxWidth, height: currentY + lineHeight), positions)
    }
}

#Preview {
    RecipientFieldView(
        label: "To:",
        recipients: .constant(["john@example.com", "jane@example.com"]),
        showExpandButton: true,
        onExpand: {}
    )
    .padding()
}
