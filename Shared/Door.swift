import Foundation

/// Every tap arrives here first: iOS only lets a widget open the app it came with.
/// The app then opens Instinct.
enum Door {
    static let url = URL(string: "instinct-now://open")!

    /// One of the links Instinct publishes as its own (instinct.com's
    /// apple-app-site-association), so iOS gives it to the app and not to Safari.
    static let instinct = URL(string: "https://instinct.com/agent")!
}
