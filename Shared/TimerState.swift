import Foundation

enum Illustration: String, CaseIterable, Codable {
    case hometime = "Hometime"
    case swimming = "Swimming"
    case lunch = "Lunch"
}

enum Backdrop: Codable, Equatable {
    case illustration(Illustration)
    case photo(UUID)

    var photoID: UUID? {
        if case let .photo(id) = self { return id }
        return nil
    }
}

struct ActivityTimer: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var seconds: Int
    var backdrop: Backdrop

    static let examples = [
        ActivityTimer(name: "Hometime", seconds: 5 * 3600, backdrop: .illustration(.hometime)),
        ActivityTimer(name: "Swimming", seconds: 30 * 60, backdrop: .illustration(.swimming)),
        ActivityTimer(name: "Lunch", seconds: 20 * 60, backdrop: .illustration(.lunch))
    ]

    var durationLabel: String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
    }
}

/// Persist an end date while running, or an exact interval while paused.
/// Neither the displayed clock nor the sand depends on the rate of screen updates.
enum Countdown: Equatable, Codable {
    case ready
    case running(until: Date)
    case paused(remaining: TimeInterval)
    case finished

    var deadline: Date? {
        if case let .running(until) = self { return until }
        return nil
    }

    var inProgress: Bool {
        switch self {
        case .running, .paused: return true
        case .ready, .finished: return false
        }
    }

    func remaining(at now: Date, duration: TimeInterval) -> TimeInterval {
        switch self {
        case .ready: return duration
        case let .running(until): return min(duration, max(0, until.timeIntervalSince(now)))
        case let .paused(remaining): return remaining
        case .finished: return 0
        }
    }

    mutating func toggle(at now: Date, duration: TimeInterval) {
        let left = remaining(at: now, duration: duration)
        switch self {
        case .ready, .finished: self = .running(until: now.addingTimeInterval(duration))
        case .running: self = left > 0 ? .paused(remaining: left) : .finished
        case .paused: self = .running(until: now.addingTimeInterval(left))
        }
    }
}

struct TimerState: Codable, Equatable {
    var timers = ActivityTimer.examples
    var selected = ActivityTimer.examples[0].id
    var countdown = Countdown.ready

    var current: ActivityTimer { timers.first { $0.id == selected } ?? timers[0] }
}
