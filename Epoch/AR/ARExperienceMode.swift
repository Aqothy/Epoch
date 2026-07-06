/// Which layer of the AR capsule experience is front-most. The AR session
/// keeps running in both modes; only Close tears it down.
enum ARExperienceMode {
    /// The live camera feed with the placed capsule and floating memories.
    case exploration
    /// The full-screen 2D pages layer (`CapsulePagesOverlay`) over the
    /// still-running AR session.
    case pages
}
