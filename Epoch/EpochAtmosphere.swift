import SwiftUI

struct DaybreakAtmosphere: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color(red: 0.992, green: 0.973, blue: 0.933),
                Color(red: 0.976, green: 0.937, blue: 0.871),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(alignment: .topLeading) {
            RadialGradient(
                colors: [EpochPalette.gold.opacity(0.12), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 420
            )
        }
    }
}

extension TimeCapsule {
    var developmentProgress: Double {
        guard !isOpened, !isDraft else { return 1 }
        let total = unlockDate.timeIntervalSince(creationDate)
        guard total > 0 else { return 1 }
        let elapsed = Date().timeIntervalSince(creationDate)
        return min(max(elapsed / total, 0.02), 1)
    }

    var daysUntilUnlock: Int {
        let calendar = Calendar.autoupdatingCurrent
        let start = calendar.startOfDay(for: Date())
        let end = calendar.startOfDay(for: unlockDate)
        return max(calendar.dateComponents([.day], from: start, to: end).day ?? 0, 0)
    }
}

private struct TemporalVeilModifier: ViewModifier {
    let progress: Double

    // At full progress both effects are no-ops, so one branch keeps the
    // view's identity stable as the capsule finishes developing.
    func body(content: Content) -> some View {
        content
            .saturation(0.25 + 0.75 * progress)
            .overlay {
                EpochPalette.cream.opacity((1 - progress) * 0.8)
            }
    }
}

extension View {
    func temporalVeil(progress: Double) -> some View {
        modifier(TemporalVeilModifier(progress: progress))
    }
}

#Preview("Temporal veil") {
    ZStack {
        DaybreakAtmosphere()
            .ignoresSafeArea()

        VStack(spacing: 24) {
            ForEach([0.15, 0.5, 0.85], id: \.self) { progress in
                EpochCoralMeshFill()
                    .overlay {
                        Text("M")
                            .font(.epochDisplay(.largeTitle))
                            .foregroundStyle(.white)
                    }
                    .frame(height: 180)
                    .temporalVeil(progress: progress)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .padding(24)
    }
    .preferredColorScheme(.light)
}

struct SealCelebrationBackground: View {
    let startDate: Date
    var duration: TimeInterval = 2.6

    var body: some View {
        TimelineView(.animation) { context in
            let progress = min(
                max(context.date.timeIntervalSince(startDate) / duration, 0), 1)
            DaybreakAtmosphere()
                .overlay {
                    RadialGradient(
                        colors: [EpochPalette.gold.opacity(0.28), .clear],
                        center: UnitPoint(x: 0.5, y: 0.62 - 0.72 * progress),
                        startRadius: 0,
                        endRadius: 340
                    )
                }
        }
    }
}
