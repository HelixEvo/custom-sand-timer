import Foundation
import Observation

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

@MainActor @Observable
final class TimerModel {
    private struct Library: Codable {
        var timers = ActivityTimer.examples
        var selected = ActivityTimer.examples[0].id
        var countdown = Countdown.ready
    }

    // ContinuousClock includes sleep and ignores edits to the device clock. The wall
    // date is only the persisted reference for a cold launch and notification scheduling.
    @ObservationIgnored private var anchor = (wall: Date(), instant: ContinuousClock().now)
    private var timerNow: Date {
        let elapsed = anchor.instant.duration(to: ContinuousClock().now).components
        return anchor.wall.addingTimeInterval(Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
    }

    private static let key = "timerLibrary.v1"
    private var library: Library {
        didSet {
            if let data = try? JSONEncoder().encode(library) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Library.self, from: data),
           !saved.timers.isEmpty, saved.timers.allSatisfy({ $0.seconds > 0 }) {
            library = saved
        } else {
            library = Library()
        }
        checkExpiry()
    }

    var timers: [ActivityTimer] { library.timers }
    var current: ActivityTimer { timers.first { $0.id == library.selected } ?? timers[0] }
    var countdown: Countdown { library.countdown }

    var remaining: TimeInterval {
        countdown.remaining(at: timerNow, duration: TimeInterval(current.seconds))
    }

    func checkExpiry() {
        let now = timerNow
        let drift = Date().timeIntervalSince(now)
        if abs(drift) > 0.5 { anchor.wall.addTimeInterval(drift) }
        guard let end = countdown.deadline else { return }
        if end <= now {
            library.countdown = .finished
        } else if abs(drift) > 0.5 {
            library.countdown = .running(until: end.addingTimeInterval(drift))
        }
    }

    func toggle() {
        let duration = TimeInterval(current.seconds)
        let now = timerNow
        library.countdown.toggle(at: now, duration: duration)
    }

    func reset() { library.countdown = .ready }

    func select(_ timer: ActivityTimer) {
        guard timer.id != current.id else { return }
        library = Library(timers: timers, selected: timer.id, countdown: .ready)
    }

    func save(_ timer: ActivityTimer) {
        var entries = timers
        var oldPhoto: UUID?
        if let index = entries.firstIndex(where: { $0.id == timer.id }) {
            oldPhoto = entries[index].backdrop.photoID
            entries[index] = timer
        } else {
            entries.append(timer)
        }
        let preserve = current.id == timer.id && current.seconds == timer.seconds
        library = Library(timers: entries, selected: timer.id, countdown: preserve ? countdown : .ready)
        if let id = oldPhoto, id != timer.backdrop.photoID { PhotoStore.remove(id: id) }
    }

    func deleteCurrent() {
        guard timers.count > 1 else { return }
        let old = current
        let entries = timers.filter { $0.id != old.id }
        library = Library(timers: entries, selected: entries[0].id, countdown: .ready)
        if let id = old.backdrop.photoID { PhotoStore.remove(id: id) }
    }
}
