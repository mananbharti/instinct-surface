import SwiftUI

/// Plays a drawing's loop in a Live Activity, with the app closed.
///
/// iOS plays neither GIFs nor SwiftUI animation here. It does keep timer text
/// ticking, so each frame sits behind a mask made of a timer, set in a font that
/// draws a solid block for one second in every cycle (see Tools/make_font.py).
/// The timers start a fraction of a second apart. Frames are opaque and stacked in
/// order, so each one covers the last the moment its mask opens.
struct ChalkLoop: View {
    let work: Work
    /// Any fixed moment in the past. The timers count from it.
    let since: Date
    var isSmall = false
    var isPlaying = true

    @Environment(\.isLuminanceReduced) private var isDimmed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { space in
            let side = max(space.size.width, space.size.height)
            ZStack {
                cell(0)
                if isPlaying && !isDimmed && !reduceMotion {
                    playing(side: side)
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func playing(side: CGFloat) -> some View {
        let (seconds, loops) = work.clockCycle
        let slots = work.frameCount * loops
        let hold = Double(seconds) / Double(slots)
        let lastSecond = Double(seconds - 1)
        let early = (1..<slots).filter { Double($0) * hold <= lastSecond }
        let late = (1..<slots).filter { Double($0) * hold > lastSecond }

        ForEach(early, id: \.self) { slot in
            cell(slot).mask { gate(opens: Double(slot) * hold, every: seconds, side: side) }
        }
        // A mask stays open for a whole second. These would still be open when the
        // loop starts again, so they share one more mask that shuts on time.
        ZStack {
            ForEach(late, id: \.self) { slot in
                cell(slot).mask { gate(opens: Double(slot) * hold, every: seconds, side: side) }
            }
        }
        .mask { gate(opens: lastSecond, every: seconds, side: side) }
    }

    private func cell(_ slot: Int) -> some View {
        Drawing.frame(work, slot % work.frameCount, small: isSmall).chalk().background(Look.slate)
    }

    private func gate(opens offset: Double, every seconds: Int, side: CGFloat) -> some View {
        let minute = (since.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 - 60
        return Text(Date(timeIntervalSinceReferenceDate: minute + offset), style: .timer)
            .font(.custom("InstinctTick\(seconds)", fixedSize: side))
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .lineLimit(1)
            // Not fixedSize(): timer text then claims a very wide line and the block
            // lands out of sight. The block overhangs this square on every side.
            .frame(width: side, height: side)
    }
}
