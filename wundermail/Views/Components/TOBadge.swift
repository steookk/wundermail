import SwiftUI

struct TOBadge: View {
    var body: some View {
        Text("TO")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(Color.blue)
            .clipShape(RoundedRectangle(cornerRadius: 3))
    }
}

#Preview {
    TOBadge()
        .padding()
}
