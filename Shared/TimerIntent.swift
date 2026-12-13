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

    @Parameter(title: "Timer") var timerID: String
    @Parameter(title: "Action") var action: String

    init() {}

    init(timerID: UUID, action: String) {
        self.timerID = timerID.uuidString
        self.action = action
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let now = Date()
        // A delayed Pause tap must never start a finished or newly selected timer.
        guard var state = TimerStorage.read(), state.current.id.uuidString == timerID,
              state.countdown.at(now).actionTitle == action else { return .result() }

        let duration = TimeInterval(state.current.seconds)
        state.countdown = state.countdown.at(now)
        state.countdown.toggle(at: now, duration: duration)
        TimerStorage.save(state)
        if TimerStorage.defaults.bool(forKey: TimerStorage.alertKey) {
            FinishAlert.update(deadline: state.countdown.deadline)
        }
        return .result()
    }
}
