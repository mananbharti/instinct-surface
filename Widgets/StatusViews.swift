import SwiftUI
import WidgetKit

/// The Home Screen widget. One arrangement at every size: the line at the top
/// left, the figure standing at the bottom, or beside it when there is width.
struct HomeView: View {
    let face: Face
    let family: WidgetFamily

    @Environment(\.widgetRenderingMode) private var rendering

    var body: some View {
        switch family {
        case .systemSmall:
            VStack(spacing: 0) {
                words(line: .footnote, lines: 2)
                    .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
                figure(inset: 12)
            }
        case .systemMedium:
            HStack(spacing: 0) {
                words(line: .headline, lines: 3, detail: .footnote)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .padding(.vertical, 18).padding(.leading, 18).padding(.trailing, 12)
                figure(inset: 14).aspectRatio(0.86, contentMode: .fit)
            }
        case .systemExtraLarge:
            HStack(spacing: 0) {
                words(line: .title, lines: 5, detail: .title3)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .padding(28)
                figure(inset: 32).aspectRatio(1, contentMode: .fit)
            }
        case .systemLarge:
            VStack(spacing: 0) {
                words(line: .title2, lines: 3, detail: .subheadline)
                    .padding(.horizontal, 22).padding(.vertical, 20)
                figure(inset: 24)
            }
        default: // systemExtraLargePortrait, new in iOS 27
            VStack(spacing: 0) {
                words(line: .largeTitle, lines: 5, detail: .title3).padding(28)
                figure(inset: 32)
            }
        }
    }

    private func words(line: Font.TextStyle, lines: Int, detail: Font.TextStyle? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(face.line)
                .font(.system(line, weight: .medium))
                .lineLimit(lines)
                .minimumScaleFactor(0.85)
                .foregroundStyle(Look.ink)
            if let detail, let text = face.detail {
                Text(text).font(.system(detail)).lineLimit(1).foregroundStyle(Look.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func figure(inset: CGFloat) -> some View {
        Drawing.still(face.work, [.systemSmall, .systemMedium].contains(family) ? .mid : .full).chalk(.bottom)
            .padding(inset)
            .background { if rendering == .fullColor { Look.slate } }
    }
}

/// The Lock Screen widgets. iOS draws these in one colour of its own.
struct LockView: View {
    let face: Face
    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryCircular:
            Drawing.still(face.work, .lock).chalk().padding(9)
                .background { AccessoryWidgetBackground().clipShape(.circle) }
                .accessibilityElement()
                .accessibilityLabel(face.line)
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Text(face.line)
                    .font(.system(.footnote, weight: .medium))
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Drawing.still(face.work, .lock).chalk().frame(width: 52)
            }
        default:
            Text(face.line)
        }
    }
}

/// The Live Activity on the Lock Screen, and on a paired Apple Watch or in CarPlay.
struct CardView: View {
    let face: Face
    let since: Date
    var isCompact = false

    var body: some View {
        HStack(spacing: 0) {
            JobWords(face: face, isCompact: isCompact)
                .padding(isCompact ? 10 : 18)
            ChalkLoop(work: face.work, since: since, isPlaying: face.isLive)
                .padding(isCompact ? 6 : 14)
                .frame(width: isCompact ? 64 : 132)
                .background(Look.slate)
        }
        .frame(height: isCompact ? nil : 132)
        .foregroundStyle(Look.ink)
        .background(Look.page)
    }
}

/// Task, line, and progress when the task has any. With no live task the line leads.
struct JobWords: View {
    let face: Face
    var isCompact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            let (first, second) = face.isLive ? (face.note ?? "Instinct", face.line) : (face.line, face.note)
            Text(first)
                .font(.system(isCompact ? .footnote : .headline, weight: .medium))
                .lineLimit(face.isLive ? 1 : 2)
            if let second {
                Text(second)
                    .font(.system(isCompact ? .caption2 : .subheadline))
                    .opacity(0.6)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if let fraction = face.fraction, let count = face.count {
                if !isCompact {
                    Text(count).font(.system(.caption)).monospacedDigit().opacity(0.6)
                }
                ProgressLine(fraction: fraction).padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
