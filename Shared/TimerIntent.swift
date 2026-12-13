import AppIntents
import Foundation

extension Countdown {
    func at(_ date: Date) -> Countdown {
        if let deadline, deadline <= date { return .finished }
        return self
    }

    var actionTitle: String {
        switch self {
        case .ready: return "Start"
        case .running: return "Pause"
        case .paused: return "Resume"
        case .finished: return "Again"
        }
    }
}

struct ToggleSandTimer: AppIntent {
    static var title: LocalizedStringResource = "Control the selected sand timer"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Timer revision") var revision: String
    @Parameter(title: "Action") var action: String

    init() {}

    init(revision: UUID, action: String) {
        self.revision = revision.uuidString
        self.action = action
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let now = Date()
        // A delayed Pause tap must never start a finished or newly selected timer.
        guard let state = TimerStorage.read(), !state.isLocked, state.revision.uuidString == revision,
              state.countdown.at(now).actionTitle == action else { return .result() }

        var countdown = state.countdown.at(now)
        countdown.toggle(at: now, duration: TimeInterval(state.timer.seconds))
        if TimerStorage.apply(countdown, to: state), TimerStorage.defaults.bool(forKey: TimerStorage.alertKey) {
            FinishAlert.update(deadline: countdown.deadline)
        }
        return .result()
    }
}
