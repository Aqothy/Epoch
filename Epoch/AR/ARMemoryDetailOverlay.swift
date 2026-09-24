import SwiftUI

/// Full-screen SwiftUI layer presented over the AR feed when a floating
/// memory is tapped: a dimmed backdrop with a card-style detail panel for
/// the item. Dismissed with the close button or a swipe down; the `.more`
/// card never presents this overlay (it routes to pages mode instead).
struct ARMemoryDetailOverlay: View {
    let item: ARPreviewItem
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            ARMemoryDetailPanel(item: item, onDismiss: onDismiss)
                .padding(.horizontal, 16)
        }
    }
}

/// The card panel itself: title bar with close button, kind-specific content,
/// and the swipe-down-to-dismiss gesture.
private struct ARMemoryDetailPanel: View {
    let item: ARPreviewItem
    let onDismiss: () -> Void

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Text(item.title)
                    .font(.epochSectionTitle)
                    .foregroundStyle(EpochPalette.ink)
                    .lineLimit(2)

                Spacer(minLength: 12)

                Button(action: onDismiss) {
                    Label("Close", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .font(.headline)
                        .foregroundStyle(EpochPalette.cocoa)
                        .padding(10)
                        .background(EpochPalette.peach.opacity(0.35), in: .circle)
                }
                .buttonStyle(EpochPlainButtonStyle())
            }

            switch item.kind {
            case .photo:
                ARPhotoDetailContent(item: item)
            case .note:
                ARNoteDetailContent(item: item)
            case .video:
                ARVideoDetailContent(item: item)
            case .audio, .more:
                // Neither lands here: orbs play/pause in place in AR and
                // the "+N more" card routes straight to pages mode. Keep a
                // graceful fallback anyway.
                ARMemoryUnavailableLabel(message: "Open pages mode to see everything.")
            }
        }
        .padding(EpochMetrics.inset)
        .background(EpochPalette.cream)
        .clipShape(.rect(cornerRadius: EpochMetrics.card))
        .offset(y: max(dragOffset, 0))
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation.height
                }
                .onEnded { value in
                    if value.translation.height > 110 {
                        onDismiss()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            dragOffset = 0
                        }
                    }
                }
        )
    }
}

private struct ARPhotoDetailContent: View {
    let item: ARPreviewItem

    var body: some View {
        if let image = item.detailImage ?? item.thumbnail {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: EpochMetrics.tile))
        } else {
            ARMemoryUnavailableLabel(message: "This photo could not be loaded.")
        }
    }
}

private struct ARNoteDetailContent: View {
    let item: ARPreviewItem

    var body: some View {
        ScrollView {
            Text(item.noteText ?? "")
                .font(.epochBody)
                .foregroundStyle(EpochPalette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .scrollIndicators(.hidden)
        .frame(maxHeight: 340)
        .background(EpochPalette.peach.opacity(0.22))
        .clipShape(.rect(cornerRadius: EpochMetrics.tile))
    }
}

private struct ARVideoDetailContent: View {
    let item: ARPreviewItem

    var body: some View {
        if let url = item.mediaURL {
            EpochVideoPlayer(url: url)
        } else {
            ARMemoryUnavailableLabel(message: "This video is unavailable on this device.")
        }
    }
}

private struct ARMemoryUnavailableLabel: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.epochFootnote)
            .foregroundStyle(EpochPalette.cocoa)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(EpochPalette.peach.opacity(0.22))
            .clipShape(.rect(cornerRadius: EpochMetrics.tile))
    }
}

#Preview("Note") {
    ARMemoryDetailOverlay(
        item: ARPreviewItem(
            kind: .note,
            title: "Note",
            noteText: String(
                repeating: "Remember the smell of pine trees on the ridge trail. ",
                count: 30
            )
        ),
        onDismiss: {}
    )
}

#Preview("Video unavailable") {
    ARMemoryDetailOverlay(
        item: ARPreviewItem(kind: .video, title: "Video"),
        onDismiss: {}
    )
}
