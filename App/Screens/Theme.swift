import BoardUI
import SwiftUI

/// The old names for colours, pointing at the design's roles. A screen loses them as it is redrawn.
enum Theme {
    static func text(_ scheme: ColorScheme) -> Color { Tone.ink.color(scheme) }
    static func secondary(_ scheme: ColorScheme) -> Color { Tone.soft.color(scheme) }
    static func brassLine(_ scheme: ColorScheme) -> Color { Tone.hot.color(scheme) }
    static func activeStatus(_ scheme: ColorScheme) -> Color { Tone.ink.color(scheme) }
    static func pill(_ scheme: ColorScheme) -> Color { Tone.wash.color(scheme) }
    static func main(_ scheme: ColorScheme) -> Color { Tone.ink.color(scheme) }
    static func accent(_ scheme: ColorScheme) -> Color { Tone.hot.color(scheme) }
    static func chosen(_ scheme: ColorScheme) -> Color { Tone.ink.color(scheme) }
    static func chosenText(_ scheme: ColorScheme) -> Color { Tone.paper.color(scheme) }
    static func solved(_ scheme: ColorScheme) -> Color { Tone.ink.color(scheme) }
    static func mark(_ scheme: ColorScheme, strong: Bool) -> Color { (strong ? Tone.ink : .soft).color(scheme) }
}
