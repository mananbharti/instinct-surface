import ActivityKit
import Foundation

/// The Live Activity for the task that is running.
struct Job: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var message: Message
        /// The app is awake and the feed has stopped answering.
        var isLost = false

        func face(isStale: Bool) -> Face {
            if isLost { return Reading.lost(last: message).face(at: .now) }
            return Reading.heard(message).face(at: isStale ? max(.now, message.expires) : message.sentAt)
        }
    }
}
