import SwiftUI

/// Black page and white type in dark, white page and black type in light, as in
/// Instinct. The drawings are chalk, so what they stand on is black in both.
enum Look {
    static let page = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    static let ink = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .white : .black })
    static let quiet = ink.opacity(0.6)
    static let slate = Color.black
}

/// The hairline that shows how far along a task is.
struct ProgressLine: View {
    let fraction: Double

    var body: some View {
        Capsule().fill(.primary.opacity(0.2))
            .overlay(alignment: .leading) {
                GeometryReader { space in
                    Capsule().fill(.primary).frame(width: space.size.width * fraction)
                }
            }
            .frame(height: 3)
            .accessibilityHidden(true)
    }
}

extension Face {
    /// "Trip to Tokyo · 3 of 7", or whichever half exists.
    var detail: String? {
        let parts = [note, count].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var count: String? {
        guard let step, let of else { return nil }
        return "\(step) of \(of)"
    }
}
