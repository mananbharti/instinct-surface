import SwiftUI

/// The only screen: what Instinct is doing. Touch it and Instinct opens.
struct StateView: View {
    let keeper: Keeper

    @Environment(\.scenePhase) private var phase
    @State private var didNotOpen = false
    @State private var isLeaving = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { clock in
            Button { Task { await leave() } } label: {
                StateLayout(face: keeper.reading?.face(at: clock.date) ?? Face(work: .idle, line: "Checking on Instinct."),
                            didNotOpen: didNotOpen)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Instinct")
        }
        .onOpenURL { _ in Task { await arriveFromATap() } }
        .onChange(of: phase) { if phase == .background { didNotOpen = false } }
        .task {
            await keeper.check()
            try? await Task.sleep(for: .seconds(1))
            if UIApplication.shared.applicationState == .active, !isLeaving { keeper.askToStayAwake() }
        }
    }

    /// A tap on a widget or the card. A running task with no card gets a moment to put
    /// one up, because only an app in front may start one.
    private func arriveFromATap() async {
        isLeaving = true
        if !keeper.hasCard {
            Task { await keeper.check() }
            for _ in 0..<14 {
                try? await Task.sleep(for: .milliseconds(50))
                if !keeper.isChecking { break }
            }
        }
        await leave()
        isLeaving = false
    }

    private func leave() async {
        // Answers false, instead of falling back to Safari, when no app takes the link.
        didNotOpen = !(await UIApplication.shared.open(Door.instinct, options: [.universalLinksOnly: true]))
    }
}

struct StateLayout: View {
    let face: Face
    let didNotOpen: Bool

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(didNotOpen ? "Instinct didn’t open. Is it installed?" : face.line)
                    .font(.system(.title, weight: .medium))
                    .foregroundStyle(Look.ink)
                if !didNotOpen {
                    if let detail = face.detail {
                        Text(detail).font(.system(.body)).foregroundStyle(Look.quiet)
                    }
                    if let fraction = face.fraction {
                        ProgressLine(fraction: fraction).foregroundStyle(Look.ink).padding(.top, 8)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24).padding(.top, 32).padding(.bottom, 28)

            // Held near its drawn size: stretched further, the chalk goes soft and heavy.
            LoopView(work: face.work)
                .frame(maxWidth: 300, maxHeight: 260)
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { Look.slate.ignoresSafeArea() }
        }
        .background { Look.page.ignoresSafeArea() }
        .contentShape(.rect)
    }
}

/// The loop at its original pace.
struct LoopView: View {
    let work: Work
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: work.frameHold)) { clock in
            let index = Int(clock.date.timeIntervalSinceReferenceDate / work.frameHold) % work.frameCount
            Drawing.frame(work, reduceMotion ? 0 : index, .full).chalk()
        }
    }
}
