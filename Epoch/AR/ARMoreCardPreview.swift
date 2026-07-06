import SwiftUI

/// "+N more" card rendered to a texture for the AR overflow card.
/// Only ever rasterized through `ImageRenderer` at a fixed pixel size, so the
/// hard-coded frame and font sizes are intentional — Dynamic Type does not
/// apply to AR textures.
struct ARMoreCardPreview: View {
    let count: Int

    var body: some View {
        VStack(spacing: 12) {
            Text("+\(count)")
                .font(.system(size: 108, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.66))

            Text("more memories")
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))

            Text("Tap to see everything")
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(width: 512, height: 366)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.31, green: 0.20, blue: 0.13),
                    Color(red: 0.16, green: 0.10, blue: 0.08),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

#Preview("More card") {
    ARMoreCardPreview(count: 7)
}
