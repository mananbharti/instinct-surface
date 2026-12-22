import ActivityKit
import Observation
import OSLog
import UIKit
import WidgetKit

private let log = Logger(subsystem: "com.mananbharti.instinctnow", category: "keeper")

/// Holds the state and keeps every surface in step with it.
@MainActor @Observable
final class Keeper {
    static let shared = Keeper()

    private(set) var reading: Reading?
    private(set) var isChecking = false

    @ObservationIgnored private let feed = Feed.main
    @ObservationIgnored private let awake = Awake()
    @ObservationIgnored private var line: Task<Void, Never>?
    @ObservationIgnored private var pulse: Task<Void, Never>?
    @ObservationIgnored private var reload: Task<Void, Never>?
    @ObservationIgnored private var widgetsShow: Message?
    @ObservationIgnored private var widgetsReloaded = Date.distantPast
    @ObservationIgnored private var isInFront = false

    /// How long a card outlives the last word of it. A quiet task stays an hour,
    /// saying so. A finished one stays ten minutes: if Instinct moves on to something
    /// else the same card carries on, which matters because iOS will not let a closed
    /// app start a new one.
    private static func cardEnds(_ message: Message) -> Date {
        message.sentAt.addingTimeInterval(message.work.isRunning ? 60 * 60 : 10 * 60)
    }

    private init() {
        reading = Feed.remembered.map(Reading.heard)
        awake.onChange = { [weak self] in self?.settle() }
    }

    var hasCard: Bool { !Activity<Job>.activities.isEmpty }

    // MARK: Asking once

    func check() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        let time = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(time) }
        await take(await feed.check())
    }

    // MARK: Following

    func cameToFront() {
        isInFront = true
        settle()
    }

    func wentBehind() {
        isInFront = false
        settle()
    }

    /// Asks for the one permission that lets the card keep up while the app is closed.
    func askToStayAwake() { awake.ask() }

    /// Stays on the line while someone is looking or a task is running, and lets go
    /// of everything otherwise.
    private func settle() {
        let isWorking = reading?.message.map {
            Date.now < Self.cardEnds($0) && ($0.work.isRunning || hasCard)
        } ?? false

        if isWorking { awake.hold() } else { awake.release() }
        log.info("settle front=\(self.isInFront) working=\(isWorking) awake=\(self.awake.isHolding) following=\(self.line != nil)")

        if isInFront || (isWorking && awake.isHolding) {
            if line == nil { line = Task { await follow() } }
            if pulse == nil { pulse = Task { await beat() } }
        } else {
            line?.cancel(); line = nil
            pulse?.cancel(); pulse = nil
        }
    }

    private func follow() async {
        var failures = 0
        while !Task.isCancelled {
            do {
                for try await message in feed.messages() {
                    failures = 0
                    log.info("line: \(message?.work.rawValue ?? "nothing new", privacy: .public)")
                    if let message {
                        await take(.heard(message))
                    } else if case .lost(let last) = reading {
                        await take(last.map(Reading.heard) ?? .silent)
                    }
                }
            } catch {
                if Task.isCancelled { return }
                failures += 1
                log.info("line dropped, \(failures) in a row: \(error.localizedDescription, privacy: .public)")
                // One dropped line is normal. Two in a row is worth saying.
                if failures >= 2 { await take(.lost(last: reading?.message)) }
            }
            try? await Task.sleep(for: .seconds(min(60, 3 * failures)))
        }
    }

    /// Time passing changes the answer too.
    private func beat() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(30))
            log.info("beat")
            if let reading, !Task.isCancelled { await take(reading) }
        }
    }

    // MARK: Telling the surfaces

    private func take(_ new: Reading) async {
        // An older message never replaces a newer one.
        if case .heard(let message) = new, let known = reading?.message, known.sentAt > message.sentAt { return }
        if reading != new { reading = new }
        await updateCard(for: new)
        updateWidgets(for: new)
        settle()
    }

    private func updateCard(for reading: Reading) async {
        let cards = Activity<Job>.activities
        guard let message = reading.message else { return }
        var state = Job.ContentState(message: message)
        if case .lost = reading { state.isLost = true }
        let content = ActivityContent(state: state, staleDate: message.expires)

        if Date.now >= Self.cardEnds(message) {
            for card in cards { await card.end(nil, dismissalPolicy: .immediate) }
        } else if !message.work.isRunning, !awake.isHolding, !isInFront {
            // About to be suspended, so iOS has to take the card down.
            for card in cards { await card.end(content, dismissalPolicy: .after(Self.cardEnds(message))) }
        } else if let card = cards.first {
            for extra in cards.dropFirst() { await extra.end(nil, dismissalPolicy: .immediate) }
            if card.content.state != state {
                log.info("card: updating to \(message.work.rawValue, privacy: .public)")
                await card.update(content)
                log.info("card: updated")
            }
        } else if message.isRunning(at: .now), !state.isLost {
            // Allowed only while the app is in front or run by a shortcut. iOS offers
            // no other way to start one without a push server.
            do { _ = try Activity.request(attributes: Job(), content: content) }
            catch { log.info("card: not started, \(error.localizedDescription, privacy: .public)") }
        }
    }

    private func updateWidgets(for reading: Reading) {
        guard case .heard(let message) = reading, message != widgetsShow, reload == nil else { return }
        let isNewDrawing = message.work != widgetsShow?.work
        // Reloads are rationed: a new drawing goes out now, a new line within three minutes.
        let earliest = isNewDrawing ? .now : widgetsReloaded.addingTimeInterval(180)
        reload = Task {
            // The widgets ask ntfy themselves, and it needs a moment to have the answer.
            try? await Task.sleep(for: .seconds(max(4, earliest.timeIntervalSinceNow)))
            widgetsShow = self.reading?.message
            widgetsReloaded = .now
            reload = nil
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
