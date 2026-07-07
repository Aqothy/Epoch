import SwiftUI

/// The map pin glyph shared by the world map and the burial location picker.
struct EpochMapPin: View {
    var isSelected = true

    var body: some View {
        Image(systemName: "mappin.circle.fill")
            .font(.system(size: 34))
            .foregroundStyle(.white, isSelected ? EpochPalette.rose : EpochPalette.coral)
            .shadow(color: EpochPalette.rose.opacity(0.4), radius: 6, y: 3)
    }
}
