import ActivityKit
import SwiftUI
import WidgetKit

struct JobActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Job.self) { context in
            JobCard(face: context.state.face(isStale: context.isStale), since: context.state.message.sentAt)
                .activityBackgroundTint(Look.page)
                .activitySystemActionForegroundColor(Look.ink)
                .widgetURL(Door.url)
        } dynamicIsland: { context in
            let face = context.state.face(isStale: context.isStale)
            let since = context.state.message.sentAt

            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 16) {
                        JobWords(face: face)
                        ChalkLoop(work: face.work, since: since, isPlaying: face.isLive).frame(width: 96)
                    }
                    .frame(height: 96)
                    .padding(.horizontal, 8)
                }
            } compactLeading: {
                figure(face, since)
            } compactTrailing: {
                if let step = face.step, let of = face.of {
                    Text("\(step)/\(of)").font(.system(.footnote, weight: .medium)).monospacedDigit()
                }
            } minimal: {
                figure(face, since)
            }
            .widgetURL(Door.url)
        }
        .supplementalActivityFamilies([.small])
    }

    private func figure(_ face: Face, _ since: Date) -> some View {
        ChalkLoop(work: face.work, since: since, isSmall: true, isPlaying: face.isLive)
            .frame(width: 28, height: 28)
    }
}

private struct JobCard: View {
    let face: Face
    let since: Date
    @Environment(\.activityFamily) private var family

    var body: some View {
        CardView(face: face, since: since, isCompact: family == .small)
    }
}

@main
struct InstinctWidgets: WidgetBundle {
    var body: some Widget {
        StatusWidget()
        JobActivity()
    }
}
