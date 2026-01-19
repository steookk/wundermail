import SwiftUI

struct StarIndicator: View {
    let isStarred: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isStarred ? "star.fill" : "star")
                .font(.subheadline)
                .foregroundStyle(isStarred ? Color.yellow : Color.gray.opacity(0.5))
        }
        .buttonStyle(.plain)
        .frame(width: 20)
    }
}

#Preview {
    HStack(spacing: 20) {
        StarIndicator(isStarred: true, action: {})
        StarIndicator(isStarred: false, action: {})
    }
    .padding()
}
