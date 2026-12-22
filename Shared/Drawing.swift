import SwiftUI

/// The drawings, straight from the asset catalogs.
enum Drawing {
    private final class Marker {}
    static let bundle = Bundle(for: Marker.self)

    /// iOS will not draw a widget whose image is much larger than the widget, so the
    /// smaller ones have a copy at their own size.
    enum Size: String { case full = "", mid = "-mid", card = "-card", lock = "-lock", small = "-small" }

    static func still(_ work: Work, _ size: Size) -> Image { Image("\(work.rawValue)-still\(size.rawValue)", bundle: bundle) }
    static func frame(_ work: Work, _ index: Int, _ size: Size) -> Image {
        Image("\(work.rawValue)-\(index)\(size.rawValue)", bundle: bundle)
    }
}

extension Image {
    /// Fits the space, keeps its proportions, and stays white chalk when the Home
    /// Screen is tinted or clear.
    func chalk(_ alignment: Alignment = .center) -> some View {
        resizable()
            .interpolation(.high)
            .widgetAccentedRenderingMode(.fullColor)
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .accessibilityHidden(true)
    }
}
