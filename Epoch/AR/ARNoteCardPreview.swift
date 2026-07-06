import SwiftUI

/// Sticky-note preview rendered to a texture for AR note cards.
/// This view is only ever rasterized through `ImageRenderer` at a fixed pixel
/// size, so the hard-coded frame and font sizes are intentional — Dynamic Type
/// does not apply to AR textures.
struct ARNoteCardPreview: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(text)
                .font(.system(size: 44, weight: .medium, design: .rounded))
                .foregroundStyle(Color(red: 0.33, green: 0.23, blue: 0.15))
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            Text("Tap to read")
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(Color(red: 0.64, green: 0.49, blue: 0.31))
        }
        .padding(36)
        .frame(width: 512, height: 366, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.99, green: 0.95, blue: 0.81),
                    Color(red: 0.97, green: 0.89, blue: 0.70),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

#Preview("Note card") {
    ARNoteCardPreview(
        text: "Remember the smell of pine trees on the ridge trail, and how we promised to come back before the leaves turned. This line should be cut off by the preview."
    )
}
