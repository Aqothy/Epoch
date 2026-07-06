import RealityKit

/// Per-entity parameters for the perpetual idle motion that keeps burst
/// entities feeling alive: a gentle vertical bob plus a slow horizontal
/// drift, phase-offset per entity. `ARIdleBobSystem` drives every entity
/// carrying this component from a single clock.
struct ARIdleBobComponent: Component {
    /// The entity's settled position; all idle motion is applied around it.
    var basePosition: SIMD3<Float>
    /// Phase offset so entities don't bob in lockstep.
    var phase: Float
    var bobAmplitude: Float
    var bobPeriod: Float
    var driftRadius: Float
    var driftPeriod: Float
    /// Accumulated animation time, advanced by the system each frame.
    var elapsedTime: Float

    init(
        basePosition: SIMD3<Float>,
        phase: Float,
        bobAmplitude: Float = 0.015,
        bobPeriod: Float = 2.6,
        driftRadius: Float = 0.02,
        driftPeriod: Float = 9,
        elapsedTime: Float = 0
    ) {
        self.basePosition = basePosition
        self.phase = phase
        self.bobAmplitude = bobAmplitude
        self.bobPeriod = bobPeriod
        self.driftRadius = driftRadius
        self.driftPeriod = driftPeriod
        self.elapsedTime = elapsedTime
    }
}
