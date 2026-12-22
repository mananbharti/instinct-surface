import SwiftUI
import Testing
import WidgetKit

/// Draws every surface at its real size, for looking at. Files go to /tmp/shots.
@MainActor @Suite struct RenderTests {
    private let faces: [(String, Face)] = [
        ("running", Face(work: .coding, line: "Wiring the booking form to the calendar.", note: "Clinic site", step: 3, of: 7, isLive: true)),
        ("short", Face(work: .searching, line: "Looking for flights.", isLive: true)),
        ("done", Face(work: .done, line: "Booked for 7:30 on Saturday.", note: "Dinner for six")),
        ("quiet", Face(work: .waiting, line: "No word since 14:02.", note: "Clinic site")),
        ("lost", Face(work: .error, line: "Can’t check on Instinct.", note: "Last word 14:02")),
        ("idle", Face(work: .idle, line: "Nothing since 14:02.")),
    ]

    private func save(_ name: String, _ size: CGSize, corner: CGFloat, _ view: some View) throws {
        for scheme in [ColorScheme.light, .dark] {
            let page: Color = scheme == .dark ? .black : .white
            let renderer = ImageRenderer(content: view
                .frame(width: size.width, height: size.height)
                .background(page).clipShape(.rect(cornerRadius: corner))
                .environment(\.colorScheme, scheme))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            try FileManager.default.createDirectory(atPath: "/tmp/shots/render", withIntermediateDirectories: true)
            try image.pngData()?.write(to: URL(filePath: "/tmp/shots/render/\(name)-\(scheme).png"))
        }
    }

    @Test func home() throws {
        let sizes: [(WidgetFamily, String, CGSize)] = [
            (.systemSmall, "1small", CGSize(width: 170, height: 170)),
            (.systemMedium, "2medium", CGSize(width: 364, height: 170)),
            (.systemLarge, "3large", CGSize(width: 364, height: 382)),
            (.systemExtraLarge, "4extralarge", CGSize(width: 716, height: 345)),
        ]
        for (family, label, size) in sizes {
            for (name, face) in faces { try save("\(label)-\(name)", size, corner: 24, HomeView(face: face, family: family)) }
        }
        if #available(iOS 27, *) {
            try save("4tall-running", CGSize(width: 364, height: 594), corner: 24,
                     HomeView(face: faces[0].1, family: .systemExtraLargePortrait))
        }
    }

    @Test func cardAndApp() throws {
        for (name, face) in faces {
            try save("5card-\(name)", CGSize(width: 372, height: 132), corner: 24, CardView(face: face, since: .now))
            try save("6watch-\(name)", CGSize(width: 184, height: 76), corner: 16, CardView(face: face, since: .now, isCompact: true))
            try save("7app-\(name)", CGSize(width: 402, height: 780), corner: 0, StateLayout(face: face, didNotOpen: name == "idle"))
        }
    }

    @Test func lockScreen() throws {
        for (name, face) in faces {
            try save("8rectangular-\(name)", CGSize(width: 172, height: 76), corner: 0, LockView(face: face, family: .accessoryRectangular))
            try save("9circular-\(name)", CGSize(width: 76, height: 76), corner: 0, LockView(face: face, family: .accessoryCircular))
        }
    }

    @Test func everyDrawingIsInTheBundle() {
        func exists(_ image: Image) -> Bool { (ImageRenderer(content: image).cgImage?.width ?? 0) > 8 }
        for work in Work.allCases {
            for size in [Drawing.Size.full, .mid, .lock] {
                #expect(exists(Drawing.still(work, size)), "\(work) still\(size.rawValue)")
            }
            for index in 0..<work.frameCount {
                #expect(exists(Drawing.frame(work, index, .full)), "\(work) \(index)")
                #expect(exists(Drawing.frame(work, index, .card)), "\(work) \(index) card")
                #expect(exists(Drawing.frame(work, index, .small)), "\(work) \(index) small")
            }
            #expect(!exists(Drawing.frame(work, work.frameCount, .full)), "\(work) has more frames than it says")
        }
    }
}
