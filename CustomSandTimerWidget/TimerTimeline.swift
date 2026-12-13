import UIKit
import WidgetKit

struct TimerEntry: TimelineEntry {
    let date: Date
    let timer: ActivityTimer
    let countdown: Countdown
    let artwork: UIImage?
    let revision: UUID?
    let isLocked: Bool

    var remaining: TimeInterval {
        countdown.remaining(at: date, duration: TimeInterval(timer.seconds))
    }

    var progress: Double { 1 - remaining / TimeInterval(timer.seconds) }

    /// Reconstruct the original start, including time already spent before a pause.
    var interval: ClosedRange<Date>? {
        guard let end = countdown.deadline else { return nil }
        return end.addingTimeInterval(-TimeInterval(timer.seconds))...end
    }
}

struct TimerTimeline: TimelineProvider {
    func placeholder(in context: Context) -> TimerEntry {
        sample(in: context)
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerEntry) -> Void) {
        // Keep saved names and personal pictures out of the widget gallery.
        completion(context.isPreview ? sample(in: context) : current(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerEntry>) -> Void) {
        let first = current(in: context)
        var entries = [first]
        if let range = first.interval {
            // Prepare a bounded set of sand levels, including the exact finish. Short
            // countdowns get a few milestones which the system may combine.
            let seconds = TimeInterval(first.timer.seconds)
            let shortTimerSteps = min(4, max(1, Int(seconds / 60)))
            let steps = min(60, max(shortTimerSteps, Int(seconds / 300)))
            for step in 1...steps {
                let date = step == steps ? range.upperBound :
                    range.lowerBound.addingTimeInterval(seconds * Double(step) / Double(steps))
                guard date > first.date else { continue }
                entries.append(TimerEntry(date: date, timer: first.timer,
                                          countdown: first.countdown.at(date),
                                          artwork: first.artwork, revision: first.revision,
                                          isLocked: first.isLocked))
            }
        }
        // After expiry the state stays fixed until a user action requests a new timeline.
        completion(Timeline(entries: entries, policy: .never))
    }

    private func current(in context: Context) -> TimerEntry {
        let now = Date()
        let saved = TimerStorage.read()
        let timer = saved?.timer ?? ActivityTimer.examples[0]
        return TimerEntry(date: now, timer: timer, countdown: saved?.countdown.at(now) ?? .ready,
                          artwork: image(timer, in: context), revision: saved?.revision,
                          isLocked: saved?.isLocked ?? false)
    }

    private func sample(in context: Context) -> TimerEntry {
        let now = Date()
        let timer = ActivityTimer.examples[1]
        return TimerEntry(date: now, timer: timer, countdown: .running(until: now.addingTimeInterval(960)),
                          artwork: image(timer, in: context), revision: UUID(), isLocked: false)
    }

    private func image(_ timer: ActivityTimer, in context: Context) -> UIImage? {
        let pixels = min(960, Int(max(context.displaySize.width, context.displaySize.height) * 2))
        return WidgetArtwork.image(for: timer.backdrop, maxPixels: pixels)
    }
}
