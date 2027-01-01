import Foundation

/// Fixed proportions of the black chibi cat (docs/fork-chibi-spec.md):
/// fat round body, big head (variant C), large ring eyes, stub legs,
/// thick tail. Not user-adjustable; the shape sliders were removed
/// with the rest of the customization UI.
struct Physique: Equatable {
    var head: Float = 1.38, eye: Float = 1.50, ear: Float = 1.0, earSpread: Float = 1.18
    var neck: Float = 0.78, length: Float = 0.64, girth: Float = 1.86
    var leg: Float = 0.62, legThick: Float = 2.0
    var tail: Float = 1.05, tailThick: Float = 1.75

    static let chibi = Physique()
}
