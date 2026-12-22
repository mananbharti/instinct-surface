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
    }

    @Test func cardAndApp() throws {
        for (name, face) in faces {
            try save("5card-\(name)", CGSize(width: 372, height: 132), corner: 24, CardView(face: face, since: .now))
            try save("6watch-\(name)", CGSize(width: 184, height: 76), corner: 16, CardView(face: face, since: .now, isCompact: true))
            try save("7app-\(name)", CGSize(width: 402, height: 780), corner: 0, StateLayout(face: face, didNotOpen: name == "idle"))
        }
    }

    @Test func everyDrawingIsInTheBundle() {
        for work in Work.allCases {
            #expect(UIImage(named: "\(work.rawValue)-still", in: Drawing.bundle, with: nil) != nil)
            for index in 0..<work.frameCount {
                #expect(UIImage(named: "\(work.rawValue)-\(index)", in: Drawing.bundle, with: nil) != nil)
                #expect(UIImage(named: "\(work.rawValue)-\(index)-small", in: Drawing.bundle, with: nil) != nil)
            }
            #expect(UIImage(named: "\(work.rawValue)-\(work.frameCount)", in: Drawing.bundle, with: nil) == nil)
        }
    }
}
