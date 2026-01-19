import SwiftUI

struct FeedCategoryBar: View {
    @Binding var selectedCategory: GmailCategory?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(GmailCategory.allCases) { category in
                CategoryButton(
                    category: category,
                    isSelected: selectedCategory == category,
                    action: {
                        if selectedCategory == category {
                            selectedCategory = nil
                        } else {
                            selectedCategory = category
                        }
                    }
                )
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

struct CategoryButton: View {
    let category: GmailCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: category.iconName)
                    .font(.caption)

                Text(category.displayName)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                isSelected
                    ? Color(hex: category.color).opacity(0.2)
                    : Color.secondary.opacity(0.1)
            )
            .foregroundStyle(
                isSelected
                    ? Color(hex: category.color)
                    : .secondary
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    FeedCategoryBar(selectedCategory: .constant(.primary))
}
