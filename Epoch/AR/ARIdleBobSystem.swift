import RealityKit

/// Animates every entity carrying an `ARIdleBobComponent`: one system clock
/// moves all idle burst entities, instead of a `Task` per card.
@MainActor
final class ARIdleBobSystem: System {
    private static let query = EntityQuery(where: .has(ARIdleBobComponent.self))

    init(scene: Scene) {}

    func update(context: SceneUpdateContext) {
        let deltaTime = Float(context.deltaTime)

        for entity in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard var bob = entity.components[ARIdleBobComponent.self] else { continue }
            bob.elapsedTime += deltaTime

            let bobAngle = (2 * .pi / bob.bobPeriod) * bob.elapsedTime + bob.phase
            let driftAngle = (2 * .pi / bob.driftPeriod) * bob.elapsedTime + bob.phase

            // Both offsets are zero at attach time so idling starts without a
            // visible jump from the entity's settled position.
            let lift = bob.bobAmplitude * (sin(bobAngle) - sin(bob.phase))
            let drift =
                SIMD3<Float>(
                    cos(driftAngle) - cos(bob.phase),
                    0,
                    sin(driftAngle) - sin(bob.phase)
                ) * bob.driftRadius

            entity.position = bob.basePosition + SIMD3<Float>(0, lift, 0) + drift
            entity.components.set(bob)
        }
    }
}
