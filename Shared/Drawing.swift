import SwiftUI

/// The drawings, straight from the asset catalogs.
enum Drawing {
    private final class Marker {}
    static let bundle = Bundle(for: Marker.self)

    static func still(_ work: Work) -> Image { Image("\(work.rawValue)-still", bundle: bundle) }
    static func frame(_ work: Work, _ index: Int, small: Bool = false) -> Image {
        Image("\(work.rawValue)-\(index)\(small ? "-small" : "")", bundle: bundle)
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
