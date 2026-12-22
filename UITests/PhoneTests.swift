import XCTest

/// Uses the app the way a person would, on a simulator, with a real feed on a
/// throwaway topic. Screenshots go to /tmp/shots.
final class PhoneTests: XCTestCase {
    private let app = XCUIApplication()
    private let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var topic: String { ProcessInfo.processInfo.environment["FEED_TOPIC"] ?? "" }

    override func setUp() { continueAfterFailure = true }

    private func say(_ body: String) {
        var request = URLRequest(url: URL(string: "https://ntfy.sh/\(topic)")!)
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        let sent = expectation(description: "sent")
        URLSession.shared.dataTask(with: request) { _, response, error in
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200, "\(String(describing: error))")
            sent.fulfill()
        }.resume()
        wait(for: [sent], timeout: 20)
        sleep(3)
    }

    private func shoot(_ name: String) {
        try? FileManager.default.createDirectory(atPath: "/tmp/shots/phone", withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: "/tmp/shots/phone/\(name).png"))
    }

    private func dump(_ name: String) {
        try? phone.debugDescription.write(toFile: "/tmp/shots/phone/\(name).txt", atomically: true, encoding: .utf8)
    }

    private func press(_ button: String) {
        XCUIDevice.shared.perform(NSSelectorFromString(button))
    }

    /// Waits for words to show on the phone, and notes how long they took.
    private func shows(_ words: String, within limit: TimeInterval) -> Bool {
        let asked = Date.now
        let found = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words))
            .firstMatch.waitForExistence(timeout: limit)
        print("SHOWS '\(words)' \(found) after \(Date.now.timeIntervalSince(asked)) s")
        return found
    }

    /// iOS offers an app's widgets only once the app has been opened.
    private func openOnce() {
        app.launch()
        let allow = phone.alerts.buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 20) { allow.tap(); sleep(2) } else { XCTFail("not asked") }
        XCUIDevice.shared.press(.home); sleep(3)
    }

    func test1LiveActivity() {
        say(#"{"state":"coding","line":"Wiring the booking form.","task":"Clinic site","step":3,"of":7}"#)
        app.launch()
        XCTAssert(app.staticTexts["Wiring the booking form."].waitForExistence(timeout: 15))
        shoot("01-app")
        let allow = phone.alerts.buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 12) { shoot("02-permission"); allow.tap() } else { XCTFail("not asked"); dump("02-none") }

        // Instinct is not on this simulator, so this has to own up.
        app.tap()
        XCTAssert(app.staticTexts["Instinct didn’t open. Is it installed?"].waitForExistence(timeout: 8))
        shoot("03-not-installed")

        XCUIDevice.shared.press(.home)
        for i in 0..<5 { sleep(2); shoot("04-island-compact-\(i)") }
        let island = phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.032))
        island.press(forDuration: 1.2)
        for i in 0..<6 { shoot("05-island-expanded-\(i)"); usleep(700_000) }
        dump("05-island")
        XCUIDevice.shared.press(.home)

        // The app is closed. Only its background session can carry this to the card.
        say(#"{"state":"searching","line":"Finding a photo of the clinic.","task":"Clinic site","step":5,"of":7}"#)
        sleep(5)
        press("pressLockButton"); sleep(2)
        press("pressLockButton"); sleep(2)
        let allowCard = phone.buttons["Allow"].firstMatch
        if allowCard.waitForExistence(timeout: 3) { allowCard.tap(); sleep(1) }
        FileManager.default.createFile(atPath: "/tmp/shots/record", contents: nil)
        for i in 0..<6 { shoot("06-lock-\(i)") }
        sleep(12)
        FileManager.default.createFile(atPath: "/tmp/shots/recorded", contents: nil)
        dump("06-lock")
        sleep(6)
        shoot("07-lock-later")
        XCTAssert(shows("Finding a photo", within: 30), "the card did not follow the feed")

        say(#"{"state":"done","line":"The site is live.","task":"Clinic site"}"#)
        sleep(4)
        press("pressLockButton"); sleep(1); press("pressLockButton"); sleep(2)
        shoot("08-lock-done")
        // The next job begins with the app still closed. The same card has to carry it.
        say(#"{"state":"email","line":"Telling the clinic.","task":"Follow-up"}"#)
        sleep(4)
        press("pressLockButton"); sleep(1); press("pressLockButton"); sleep(2)
        shoot("09-lock-next")
        XCTAssert(shows("Telling the clinic", within: 30), "the next task did not show")
        XCUIDevice.shared.press(.home)
    }

    func test2HomeWidget() {
        openOnce()
        say(#"{"state":"planning","line":"Laying out the week in Tokyo.","task":"Trip","step":2,"of":5}"#)
        XCUIDevice.shared.press(.home); sleep(1)
        XCUIDevice.shared.press(.home); sleep(2)
        phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        sleep(1)
        shoot("20-edit"); dump("20-edit")
        for label in ["Edit", "Add Widget"] {
            let button = phone.buttons[label].firstMatch
            if button.waitForExistence(timeout: 5) { button.tap(); sleep(1) }
        }
        shoot("21-gallery"); dump("21-gallery")
        let search = phone.searchFields.firstMatch
        guard search.waitForExistence(timeout: 8) else { return XCTFail("no gallery") }
        search.tap(); search.typeText("Instinct"); sleep(2)
        shoot("22-search"); dump("22-search")
        let row = phone.cells["Instinct Now"].firstMatch
        guard row.waitForExistence(timeout: 5) else { return XCTFail("not in the gallery") }
        row.tap(); sleep(2)
        shoot("23-pick"); dump("23-pick")
        phone.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        sleep(3)
        XCUIDevice.shared.press(.home); sleep(8)
        shoot("24-home"); dump("24-home")
        let widget = phone.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS 'Laying out the week'")).firstMatch
        XCTAssert(widget.waitForExistence(timeout: 20), "the widget did not read the feed")
        if widget.exists { widget.tap() }
        XCTAssert(app.wait(for: .runningForeground, timeout: 8), "a tap did not open the app")
        sleep(2)
        shoot("25-after-tap")
    }

    func test3LockScreenWidget() {
        openOnce()
        say(#"{"state":"reading","line":"Reading the lease.","task":"Lease renewal"}"#)
        XCUIDevice.shared.press(.home); sleep(1)
        press("pressLockButton"); sleep(2); press("pressLockButton"); sleep(2)
        let customize = phone.buttons["Customize"].firstMatch
        for _ in 0..<4 where !customize.exists {
            phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 2)
            _ = customize.waitForExistence(timeout: 5)
        }
        shoot("30-posters"); dump("30-posters")
        guard customize.exists else { return XCTFail("no Customize") }
        customize.tap(); sleep(3)
        shoot("31-customize"); dump("31-customize")
        sleep(5)
        let add = phone.buttons["grouped-widgets-reticle-view"].firstMatch
        let listed = phone.descendants(matching: .any).matching(NSPredicate(format: "label == 'Batteries'")).firstMatch
        for i in 0..<5 where !listed.exists {
            if add.exists { add.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
            print("SHOWS the widget list \(listed.waitForExistence(timeout: 12)) on try \(i + 1)")
        }
        sleep(2)
        shoot("32-add"); dump("32-add")
        let mine = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Instinct Now'"))
        let list = phone.collectionViews.firstMatch
        for _ in 0..<5 where !(mine.firstMatch.exists && mine.firstMatch.isHittable) { list.swipeUp(); sleep(1) }
        shoot("33-list"); dump("33-list")
        guard mine.firstMatch.exists else { return XCTFail("not offered") }
        mine.firstMatch.tap(); sleep(3)
        shoot("34-mine"); dump("34-mine")
        for size in ["Circular", "Rectangular"] {
            let tile = phone.buttons.matching(NSPredicate(format: "value CONTAINS %@", size)).firstMatch
            if tile.waitForExistence(timeout: 5) { tile.tap() } else { XCTFail("no \(size) size") }
            sleep(3)
            shoot("35-added-\(size)"); dump("35-added-\(size)")
        }
        // The picker, then the list behind it, then the editor, then the row of Lock Screens.
        let done = phone.buttons["editing-done"].firstMatch
        for _ in 0..<3 where !(done.exists && done.isHittable) {
            let close = phone.buttons.matching(NSPredicate(format: "label ==[c] 'close'")).firstMatch
            if close.exists { close.tap() } else { phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap() }
            sleep(2)
        }
        if done.exists { done.tap(); sleep(4) } else { XCTFail("no Done"); dump("35-stuck") }
        shoot("36-row"); dump("36-row")
        if customize.exists { phone.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap(); sleep(3) }
        shoot("36-set"); dump("36-set")
        press("pressLockButton"); sleep(2); press("pressLockButton"); sleep(4)
        shoot("37-lock"); dump("37-lock")
        let widget = phone.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Reading the lease'")).firstMatch
        XCTAssert(widget.waitForExistence(timeout: 10), "no Lock Screen widget")
        if widget.exists { widget.tap() }
        XCTAssert(app.wait(for: .runningForeground, timeout: 10), "a tap on the Lock Screen did not open the app")
        sleep(1)
        shoot("38-after-tap")
    }

    /// iOS drops a card whose pictures it finds too large, so every state gets a turn.
    func test4EveryState() {
        say(#"{"state":"coding","line":"State coding.","task":"Every state"}"#)
        openOnce()
        for state in ["building", "celebrate", "coding", "connect", "data", "done", "email", "error", "idle", "listening",
                      "ordering", "painting", "planning", "reading", "searching", "teaching", "testing", "thinking",
                      "transcribe", "translate", "uploading", "video", "waiting", "writing"] {
            say(#"{"state":"\#(state)","line":"State \#(state).","task":"Every state"}"#)
            press("pressLockButton"); sleep(1); press("pressLockButton"); sleep(2)
            XCTAssert(shows("State \(state).", within: 45), "\(state) never reached the card")
            shoot("40-\(state)")
        }
    }
}
