import Foundation
import Observation

@MainActor @Observable
final class TimerModel {
    // ContinuousClock includes sleep and ignores edits to the device clock. The wall
    // date is only the persisted reference for a cold launch and notification scheduling.
    @ObservationIgnored private var anchor = (wall: Date(), instant: ContinuousClock().now)
    private var timerNow: Date {
        let elapsed = anchor.instant.duration(to: ContinuousClock().now).components
        return anchor.wall.addingTimeInterval(Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
    }

    private var library: TimerState {
        didSet {
            // Do not echo an action received from the widget back to the extension.
            if library != TimerStorage.read() { TimerStorage.save(library) }
        }
    }

    init() {
        library = TimerStorage.initialState()
        checkExpiry()
    }

    func syncFromWidget() {
        if let stored = TimerStorage.read(), stored != library {
            library = stored
        }
        checkExpiry()
    }

    var timers: [ActivityTimer] { library.timers }
    var current: ActivityTimer { library.current }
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
        library = TimerState(timers: timers, selected: timer.id, countdown: .ready)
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
        library = TimerState(timers: entries, selected: timer.id, countdown: preserve ? countdown : .ready)
        if let id = oldPhoto, id != timer.backdrop.photoID { PhotoStore.remove(id: id) }
    }

    func deleteCurrent() {
        guard timers.count > 1 else { return }
        let old = current
        let entries = timers.filter { $0.id != old.id }
        library = TimerState(timers: entries, selected: entries[0].id, countdown: .ready)
        if let id = old.backdrop.photoID { PhotoStore.remove(id: id) }
    }
}
