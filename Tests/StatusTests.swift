import Foundation
import Testing

private let sent = Date(timeIntervalSince1970: 1_800_000_000) // Fri 15 Jan 2027, 08:00 UTC
private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func message(_ body: String) -> Message? { Message(body: body, sentAt: sent) }
private func face(_ reading: Reading, minutes: Double) -> Face {
    reading.face(at: sent + minutes * 60, calendar: utc, locale: Locale(identifier: "en_GB"))
}

@Suite struct StatusTests {
    @Test func readsAFullMessage() throws {
        let m = try #require(message(#"{"state":"Coding","line":" Wiring  the\nform. ","task":"Site","step":3,"of":7}"#))
        #expect(m == Message(work: .coding, line: "Wiring the form.", task: "Site", step: 3, of: 7, sentAt: sent))
    }

    @Test func aStateAloneIsEnough() {
        #expect(message(#"{"state":"email"}"#)?.line == "Handling email.")
        #expect(message(#"{"state":"done","line":"  "}"#)?.line == "Done.")
    }

    @Test func anUnknownStateKeepsItsLine() {
        let m = message(#"{"state":"negotiating","line":"Talking to the airline."}"#)
        #expect(m?.work == .thinking && m?.line == "Talking to the airline.")
    }

    @Test func rubbishIsNotAMessage() {
        #expect(message("hello") == nil)
        #expect(message(#"{"line":"no state"}"#) == nil)
    }

    @Test func progressIsWholeAndInRange() {
        #expect(message(#"{"state":"data","step":9,"of":7}"#)?.step == 7)
        #expect(message(#"{"state":"data","step":3}"#)?.step == nil)
        #expect(message(#"{"state":"data","step":3,"of":0}"#)?.of == nil)
    }

    @Test func runningWorkGoesQuiet() throws {
        let reading = Reading.heard(try #require(message(#"{"state":"coding","line":"Coding.","task":"Site","step":1,"of":2}"#)))
        #expect(face(reading, minutes: 14.9).line == "Coding.")
        #expect(face(reading, minutes: 14.9).isLive)
        let quiet = face(reading, minutes: 15)
        #expect(quiet == Face(work: .waiting, line: "No word since 08:00.", note: "Site"))
        #expect(reading.turns(after: sent) == sent + 15 * 60)
        #expect(reading.turns(after: sent + 15 * 60) == nil)
    }

    @Test func aResultStaysThenSettles() throws {
        let reading = Reading.heard(try #require(message(#"{"state":"done","line":"Booked."}"#)))
        #expect(face(reading, minutes: 119).line == "Booked.")
        #expect(!face(reading, minutes: 1).isLive)
        #expect(face(reading, minutes: 120) == Face(work: .idle, line: "Nothing since 08:00."))
        #expect(face(reading, minutes: 60 * 24).line.contains("Fri"))
    }

    @Test func aFailedCheckNeverShowsTheOldLine() throws {
        let last = try #require(message(#"{"state":"coding","line":"Coding."}"#))
        let lost = face(.lost(last: last), minutes: 1)
        #expect(lost.work == .error && lost.line == "Can’t check on Instinct." && lost.note == "Last word 08:00")
        #expect(face(.lost(last: nil), minutes: 1).note == nil)
        #expect(face(.silent, minutes: 1).line == "Nothing from Instinct yet.")
    }

    @Test func readsTheFeedsOwnLines() throws {
        #expect(try Feed.message(in: #"{"id":"a","time":1,"event":"keepalive","topic":"t"}"#) == nil)
        let m = try Feed.message(in: #"{"id":"a","time":1800000000,"event":"message","topic":"t","message":"{\"state\":\"video\"}"}"#)
        #expect(m?.work == .video && m?.sentAt == sent)
        #expect(throws: (any Error).self) {
            try Feed.message(in: #"{"id":"a","time":1,"event":"message","topic":"t","message":"hi"}"#)
        }
    }

    @Test func everyLoopFitsItsClock() {
        for work in Work.allCases {
            let (seconds, loops) = work.clockCycle
            #expect(60 % seconds == 0)
            let pace = Double(seconds) / Double(loops) / (work.frameHold * Double(work.frameCount))
            #expect(abs(pace - 1) < 0.11, "\(work) runs at \(pace)")
        }
    }
}
