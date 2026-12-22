import SwiftUI
import WidgetKit

struct StatusEntry: TimelineEntry {
    let date: Date
    let face: Face
}

struct StatusProvider: TimelineProvider {
    /// The gallery's example. It is never shown as news.
    private static let example = Face(work: .searching, line: "What Instinct is doing, in a line.")

    func placeholder(in context: Context) -> StatusEntry { StatusEntry(date: .now, face: Self.example) }

    func getSnapshot(in context: Context, completion: @escaping (StatusEntry) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        Task { completion(StatusEntry(date: .now, face: await Feed.main.check().face(at: .now))) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatusEntry>) -> Void) {
        Task {
            let reading = await Feed.main.check()
            completion(Self.timeline(for: reading, now: .now))
        }
    }

    /// Now, and the moment this stops being believable. The second entry is already
    /// on the phone, so the widget owns up on time even if iOS never lets it ask again.
    static func timeline(for reading: Reading, now: Date) -> Timeline<StatusEntry> {
        var entries = [StatusEntry(date: now, face: reading.face(at: now))]
        if let turn = reading.turns(after: now) {
            entries.append(StatusEntry(date: turn, face: reading.face(at: turn)))
        }
        // iOS allows a widget roughly 40 to 70 refreshes a day and decides when.
        let minutes: Double = switch reading {
        case .lost: 5
        case .heard(let message) where message.isRunning(at: now): 10
        default: 30
        }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(minutes * 60)))
    }
}

struct StatusWidget: Widget {
    /// Every size iOS has. The large ones appear where the device offers them.
    private static let families: [WidgetFamily] = {
        var all: [WidgetFamily] = [
            .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ]
        if #available(iOS 27, *) { all.append(.systemExtraLargePortrait) }
        return all
    }()

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "status", provider: StatusProvider()) { entry in
            StatusEntryView(face: entry.face)
        }
        .configurationDisplayName("Instinct")
        .description("What Instinct is doing.")
        .supportedFamilies(Self.families)
        .contentMarginsDisabled()
    }
}

private struct StatusEntryView: View {
    let face: Face
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular, .accessoryRectangular, .accessoryInline:
                LockView(face: face, family: family)
            default:
                HomeView(face: face, family: family)
            }
        }
        .containerBackground(Look.page, for: .widget)
        .widgetURL(Door.url)
    }
}
