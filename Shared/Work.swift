import Foundation

/// The 24 things Instinct can be doing. Each has its own drawing.
enum Work: String, Codable, CaseIterable, Sendable {
    case building, celebrate, coding, connect, data, done, email, error
    case idle, listening, ordering, painting, planning, reading, searching, teaching
    case testing, thinking, transcribe, translate, uploading, video, waiting, writing

    /// False once there is nothing left to follow.
    var isRunning: Bool {
        switch self {
        case .idle, .done, .celebrate, .error: false
        default: true
        }
    }

    /// Said when a message carries a state and no line of its own.
    var plainLine: String {
        switch self {
        case .building: "Building."
        case .celebrate: "It worked."
        case .coding: "Writing code."
        case .connect: "Connecting."
        case .data: "Working through the numbers."
        case .done: "Done."
        case .email: "Handling email."
        case .error: "Something went wrong."
        case .idle: "Nothing running."
        case .listening: "Listening."
        case .ordering: "Placing an order."
        case .painting: "Drawing."
        case .planning: "Planning."
        case .reading: "Reading."
        case .searching: "Searching."
        case .teaching: "Explaining."
        case .testing: "Testing."
        case .thinking: "Thinking."
        case .transcribe: "Transcribing."
        case .translate: "Translating."
        case .uploading: "Uploading."
        case .video: "Editing video."
        case .waiting: "Waiting."
        case .writing: "Writing."
        }
    }

    // MARK: The loop, as drawn

    var frameCount: Int {
        switch self {
        case .idle: 15
        case .searching: 11
        case .video: 10
        default: 13
        }
    }

    /// How long each frame is held in the original GIF.
    var frameHold: TimeInterval {
        switch self {
        case .celebrate: 0.14
        case .done, .error, .painting: 0.17
        case .idle, .waiting: 0.20
        case .searching, .video: 0.24
        default: 0.19
        }
    }

    /// A Live Activity can only animate off the clock, in whole seconds, so there
    /// the loop runs `loops` times every `seconds`. Within 5% of the original for
    /// most states and 10% for the 0.14 s and 0.17 s ones. The app itself plays
    /// `frameHold` exactly.
    var clockCycle: (seconds: Int, loops: Int) {
        switch self {
        case .idle: (3, 1)
        case .celebrate, .done, .error, .painting: (2, 1)
        default: (5, 2)
        }
    }
}
