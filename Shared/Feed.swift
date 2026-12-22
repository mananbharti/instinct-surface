import Foundation

/// The one place the state comes from: an ntfy topic that Instinct posts to.
/// The app and the widgets each read it themselves.
struct Feed: Sendable {
    let base: URL

    static let main = Feed(bundle: .main)

    init(base: URL) { self.base = base }

    /// The address is set at build time, in Feed.xcconfig.
    init(bundle: Bundle) {
        let host = bundle.object(forInfoDictionaryKey: "FeedHost") as? String ?? ""
        let topic = bundle.object(forInfoDictionaryKey: "FeedTopic") as? String ?? ""
        base = URL(string: "https://\(host)/\(topic)") ?? URL(string: "https://invalid.invalid")!
    }

    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.requestCachePolicy = .reloadIgnoringLocalCacheData
        // ntfy sends a keepalive every 45 s, so a longer silence is a dead line.
        settings.timeoutIntervalForRequest = 70
        return URLSession(configuration: settings)
    }()

    // MARK: Asking once

    func check() async -> Reading {
        for attempt in 0..<2 {
            do {
                guard let fresh = try await latest() else {
                    // ntfy forgets after 12 hours; the phone does not.
                    return Self.remembered.map(Reading.heard) ?? .silent
                }
                // For a second or two after a post, ntfy still answers with the one before it.
                if let known = Self.remembered, known.sentAt > fresh.sentAt { return .heard(known) }
                Self.remembered = fresh
                return .heard(fresh)
            } catch {
                if attempt == 0 { try? await Task.sleep(for: .seconds(1)) }
            }
        }
        return .lost(last: Self.remembered)
    }

    private func latest() async throws -> Message? {
        var request = URLRequest(url: url(polling: true))
        request.timeoutInterval = 8
        let (data, response) = try await Self.session.data(for: request)
        try Self.require(response)
        return try String(decoding: data, as: UTF8.self)
            .split(separator: "\n")
            .compactMap { try Self.message(in: String($0)) }
            .last
    }

    // MARK: Staying on the line

    /// The latest message, then each new one as it is sent, until the line drops.
    /// nil means the feed is there and had nothing new to say.
    func messages() -> AsyncThrowingStream<Message?, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await Self.session.bytes(from: url(polling: false))
                    try Self.require(response)
                    for try await line in bytes.lines {
                        let message = try Self.message(in: line)
                        if let message { Self.remembered = message }
                        continuation.yield(message)
                    }
                    continuation.finish(throwing: URLError(.networkConnectionLost))
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: The wire

    private func url(polling: Bool) -> URL {
        base.appending(path: "json").appending(queryItems:
            (polling ? [URLQueryItem(name: "poll", value: "1")] : []) + [URLQueryItem(name: "since", value: "latest")])
    }

    private static func require(_ response: URLResponse) throws {
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    }

    /// nil for ntfy's own lines (open, keepalive). Throws for a message that cannot
    /// be read, because skipping it would show older news as if it were current.
    static func message(in line: String) throws -> Message? {
        struct Envelope: Decodable {
            var event: String
            var time: TimeInterval
            var message: String?
        }
        let envelope = try JSONDecoder().decode(Envelope.self, from: Data(line.utf8))
        guard envelope.event == "message" else { return nil }
        guard let message = Message(body: envelope.message ?? "", sentAt: Date(timeIntervalSince1970: envelope.time))
        else { throw URLError(.cannotParseResponse) }
        return message
    }

    // MARK: The last word

    static var remembered: Message? {
        get {
            UserDefaults.standard.data(forKey: "lastMessage")
                .flatMap { try? JSONDecoder().decode(Message.self, from: $0) }
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "lastMessage") }
    }
}
