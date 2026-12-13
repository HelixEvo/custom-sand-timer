import Foundation
import WidgetKit

enum TimerStorage {
    static let libraryKey = "timerLibrary.v1"
    static let alertKey = "alertOnFinish"
    private static let group = Bundle.main.object(forInfoDictionaryKey: "TimerAppGroup") as? String
    static let containerURL = group.flatMap {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
    }
    static let defaults: UserDefaults = {
        guard containerURL != nil, let group, let suite = UserDefaults(suiteName: group) else {
            // The app can still work locally on a build without App Group signing.
            return .standard
        }
        return suite
    }()

    static func read(from store: UserDefaults = defaults) -> TimerState? {
        guard let data = store.data(forKey: libraryKey),
              let state = try? JSONDecoder().decode(TimerState.self, from: data),
              !state.timers.isEmpty, state.timers.allSatisfy({ $0.seconds > 0 }) else { return nil }
        return state
    }

    #if !WIDGET_EXTENSION
    static func initialState() -> TimerState {
        if let state = read() { return state }

        // Preserve the existing timer IDs, photos, deadline and alert preference on upgrade.
        let state = read(from: .standard) ?? TimerState()
        defaults.set(UserDefaults.standard.bool(forKey: alertKey), forKey: alertKey)
        save(state)
        return state
    }
    #endif

    static func save(_ state: TimerState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: libraryKey)
        // The other installed widget style needs to refresh too.
        WidgetCenter.shared.reloadAllTimelines()
    }
}
