import Foundation

/// One thing Instinct said, and when it said it.
struct Message: Codable, Hashable, Sendable {
    var work: Work
    var line: String
    var task: String?
    var step: Int?
    var of: Int?
    var sentAt: Date

    /// Running work with no word for this long is no longer believed.
    static let quietAfter: TimeInterval = 15 * 60
    /// A result stays up longer: "Done." is still true an hour later.
    static let settledFor: TimeInterval = 2 * 60 * 60

    var expires: Date {
        sentAt.addingTimeInterval(work.isRunning ? Self.quietAfter : Self.settledFor)
    }

    func isRunning(at now: Date) -> Bool { work.isRunning && now < expires }
}

extension Message {
    /// {"state":"coding","line":"…","task":"…","step":3,"of":7}. Only `state` is required.
    init?(body: String, sentAt: Date) {
        struct Body: Decodable {
            var state: String
            var line: String?
            var task: String?
            var step: Int?
            var of: Int?
        }
        guard let body = try? JSONDecoder().decode(Body.self, from: Data(body.utf8)) else { return nil }
        // A state with no drawing still has a true line; the drawing falls back to thinking.
        let work = Work(rawValue: body.state.lowercased()) ?? .thinking
        self.work = work
        self.line = Self.tidy(body.line) ?? work.plainLine
        self.task = Self.tidy(body.task)
        if let step = body.step, let of = body.of, of > 0 {
            self.step = min(max(step, 0), of)
            self.of = of
        }
        self.sentAt = sentAt
    }

    private static func tidy(_ text: String?) -> String? {
        guard let text else { return nil }
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.isEmpty ? nil : String(words.prefix(140))
    }
}

/// What came of asking.
enum Reading: Codable, Hashable, Sendable {
    case heard(Message)
    /// The feed answered and has never had anything in it.
    case silent
    /// The feed could not be reached or read.
    case lost(last: Message?)

    var message: Message? {
        switch self {
        case .heard(let message): message
        case .silent: nil
        case .lost(let last): last
        }
    }
}

/// What a surface shows. Every surface gets it from `Reading.face(at:)`, so no
/// two of them can disagree.
struct Face: Hashable, Sendable {
    var work: Work
    var line: String
    var note: String?
    var step: Int?
    var of: Int?
    /// Current word of running work, as opposed to a result or an absence.
    var isLive = false

    var fraction: Double? {
        guard let step, let of else { return nil }
        return Double(step) / Double(of)
    }
}

extension Reading {
    func face(at now: Date, calendar: Calendar = .current, locale: Locale = .current) -> Face {
        func time(_ date: Date) -> String {
            var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .hour().minute()
            if !calendar.isDate(date, inSameDayAs: now) { style = style.weekday(.abbreviated) }
            return date.formatted(style)
        }

        switch self {
        case .silent:
            return Face(work: .idle, line: "Nothing from Instinct yet.")
        case .lost(let last):
            return Face(work: .error, line: "Can’t check on Instinct.",
                        note: last.map { "Last word \(time($0.sentAt))" })
        case .heard(let message) where now < message.expires:
            return Face(work: message.work, line: message.line, note: message.task,
                        step: message.step, of: message.of, isLive: message.work.isRunning)
        case .heard(let message) where message.work.isRunning:
            return Face(work: .waiting, line: "No word since \(time(message.sentAt)).", note: message.task)
        case .heard(let message):
            return Face(work: .idle, line: "Nothing since \(time(message.sentAt)).")
        }
    }

    /// When this reading stops being true by itself, if it will.
    func turns(after now: Date) -> Date? {
        guard case .heard(let message) = self, message.expires > now else { return nil }
        return message.expires
    }
}
