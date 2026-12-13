import Foundation
import WidgetKit

enum ChildLockMode: String, Codable {
    case hold, pin
}

/// The app publishes the selected activity. A widget can only update its countdown.
/// Each side owns one key, so an old widget action cannot replace the timer library.
struct TimerSession: Codable {
    let id: UUID
    let timer: ActivityTimer
    var countdown: Countdown
    // Sessions written before Child Lock omit this field.
    let childLock: ChildLockMode?
    var lastAction: UUID?

    var isLocked: Bool { childLock != nil }
    var revision: UUID { lastAction ?? id }
}

enum TimerStorage {
    private static let sessionKey = "selectedTimer.v1"
    static let actionKey = "timerAction.v1"
    static let alertKey = "alertOnFinish"
    private static let group = Bundle.main.object(forInfoDictionaryKey: "TimerAppGroup") as? String
    static let containerURL = group.flatMap {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
    }
    static let defaults: UserDefaults = {
        guard containerURL != nil, let group, let suite = UserDefaults(suiteName: group) else {
            return .standard
        }
        return suite
    }()

    private struct Action: Codable {
        let sessionID: UUID
        let revision: UUID
        let countdown: Countdown
    }

    static func read() -> TimerSession? {
        let decoder = JSONDecoder()
        guard let data = defaults.data(forKey: sessionKey),
              var session = try? decoder.decode(TimerSession.self, from: data),
              session.timer.seconds > 0 else { return nil }
        if !session.isLocked, let change = defaults.data(forKey: actionKey),
           let action = try? decoder.decode(Action.self, from: change),
           action.sessionID == session.id {
            session.countdown = action.countdown
            session.lastAction = action.revision
        }
        return session
    }

    #if !WIDGET_EXTENSION
    static func publish(_ timer: ActivityTimer, countdown: Countdown, childLock: ChildLockMode?) {
        // Rotating the session ID also invalidates taps queued before a lock or unlock.
        let session = TimerSession(id: UUID(), timer: timer, countdown: countdown, childLock: childLock)
        guard let data = try? JSONEncoder().encode(session) else { return }
        defaults.set(data, forKey: sessionKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
    #endif

    static func apply(_ countdown: Countdown, to session: TimerSession) -> Bool {
        let action = Action(sessionID: session.id, revision: UUID(), countdown: countdown)
        guard let current = read(), !current.isLocked, current.revision == session.revision,
              let data = try? JSONEncoder().encode(action) else { return false }
        defaults.set(data, forKey: actionKey)
        guard read()?.revision == action.revision else { return false }
        WidgetCenter.shared.reloadAllTimelines()
        return true
    }
}
