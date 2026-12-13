import Foundation
import Observation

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
    private(set) var childLock = TimerStorage.read()?.childLock
    var isLocked: Bool { childLock != nil }

    private var library: Library {
        didSet {
            if let data = try? JSONEncoder().encode(library) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
            if let session = TimerStorage.read(), session.timer == current,
               session.countdown == countdown, session.childLock == childLock {
                return
            }
            TimerStorage.publish(current, countdown: countdown, childLock: childLock)
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Library.self, from: data),
           !saved.timers.isEmpty, saved.timers.allSatisfy({ $0.seconds > 0 }) {
            library = saved
        } else {
            library = Library()
            // Give the initial timers stable IDs even if the first Start tap is in a widget.
            if let data = try? JSONEncoder().encode(library) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
        // Keep the existing on-device library and full-resolution photos private.
        if let session = TimerStorage.read(), session.timer == current {
            syncFromWidget()
        } else {
            checkExpiry()
            TimerStorage.publish(current, countdown: countdown, childLock: childLock)
        }
    }

    var lockActionTitle: String {
        switch countdown {
        case .running: return "Lock controls"
        case .paused: return "Resume and lock"
        case .ready, .finished: return "Start and lock"
        }
    }

    func setChildLock(_ mode: ChildLockMode?) {
        guard isLocked != (mode != nil) else { return }
        let startOnLock = mode != nil && countdown.deadline == nil
        syncFromWidget()
        childLock = mode
        if startOnLock && countdown.deadline == nil {
            // Only the explicit Start/Resume and lock buttons start a countdown.
            library.countdown.toggle(at: timerNow, duration: TimeInterval(current.seconds))
            return
        }
        TimerStorage.publish(current, countdown: countdown, childLock: childLock)
    }

    func syncFromWidget() {
        if !isLocked, let session = TimerStorage.read(), session.timer == current, session.countdown != countdown {
            // The new deadline already uses the widget's current wall clock.
            anchor = (wall: Date(), instant: ContinuousClock().now)
            library.countdown = session.countdown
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
        guard !isLocked else { return }
        let duration = TimeInterval(current.seconds)
        let now = timerNow
        library.countdown.toggle(at: now, duration: duration)
    }

    func reset() {
        guard !isLocked else { return }
        library.countdown = .ready
    }

    func select(_ timer: ActivityTimer) {
        guard !isLocked, timer.id != current.id else { return }
        library = Library(timers: timers, selected: timer.id, countdown: .ready)
    }

    func save(_ timer: ActivityTimer) {
        guard !isLocked else { return }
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
        guard !isLocked, timers.count > 1 else { return }
        let old = current
        let entries = timers.filter { $0.id != old.id }
        library = Library(timers: entries, selected: entries[0].id, countdown: .ready)
        if let id = old.backdrop.photoID { PhotoStore.remove(id: id) }
    }
}
