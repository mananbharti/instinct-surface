import AppIntents
import BackgroundTasks
import SwiftUI

@main
struct InstinctNow: App {
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup { StateView(keeper: .shared) }
            .onChange(of: phase) {
                switch phase {
                case .active: Keeper.shared.cameToFront()
                case .background:
                    Keeper.shared.wentBehind()
                    Self.askForALaterLook()
                default: break
                }
            }
            .backgroundTask(.appRefresh("check")) {
                await Self.askForALaterLook()
                await Keeper.shared.check()
            }
    }

    /// For when the app cannot stay awake. iOS picks the time.
    private static func askForALaterLook() {
        let request = BGAppRefreshTaskRequest(identifier: "check")
        request.earliestBeginDate = .now + 15 * 60
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// In Shortcuts. Run from an automation it can put the card up with the app closed,
/// which iOS otherwise allows only through push.
struct CheckOnInstinct: LiveActivityIntent {
    static let title: LocalizedStringResource = "Check on Instinct"
    static let description = IntentDescription("Reads what Instinct is doing and updates the Lock Screen.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        await Keeper.shared.check()
        let face = await Keeper.shared.reading?.face(at: .now)
        return .result(value: face?.line ?? "")
    }
}
