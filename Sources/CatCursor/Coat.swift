import CoreGraphics
import Foundation
import simd

/// The one cat: a fixed black chibi form. There is no coat editor,
/// template library, photo coat, or import/export format anymore;
/// this type only carries the colours and proportions the rig and
/// shader need.
struct Coat: Equatable {
    var base = "#17171B"
    var eye = "#F5B83D"
    var nose = "#17171B"
    var earInner = "#17171B"
    var yarn = "#E2574C"
    var physique = Physique.chibi

    static let black = Coat()

    static func rgb(_ hex: String) -> V3 {
        let v = UInt32(hex.hasPrefix("#") ? hex.dropFirst() : hex[...], radix: 16) ?? 0x17171B
        return V3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255
    }
    func cg(_ hex: String) -> CGColor {
        let c = Coat.rgb(hex)
        return CGColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1)
    }
}
