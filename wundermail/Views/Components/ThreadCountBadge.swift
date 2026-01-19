import SwiftUI

struct ThreadCountBadge: View {
    let count: Int

    var body: some View {
        HStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 10, weight: .medium))

            Image(systemName: "arrow.2.squarepath")
                .font(.system(size: 8))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(Color.secondary.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

#Preview {
    HStack(spacing: 12) {
        ThreadCountBadge(count: 3)
        ThreadCountBadge(count: 12)
        ThreadCountBadge(count: 99)
    }
    .padding()
}
