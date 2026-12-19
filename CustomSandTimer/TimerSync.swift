import CloudKit
import Combine
import SwiftUI

@MainActor
struct TimerSync: ViewModifier {
    let model: TimerModel
    let showTime: Bool
    let stayAwake: Bool
    let editing: Bool
    @Binding var presented: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var refresh = UUID()
    @State private var connecting = false
    @State private var status = ""

    private struct Request: Equatable {
        let settings: TimerSettings
        let protectCurrent: Bool
        let refresh: UUID
    }

    private var request: Request? {
        guard model.syncEnabled, scenePhase == .active, !editing else { return nil }
        let settings = TimerSettings(timers: model.timers, showTime: showTime, stayAwake: stayAwake)
        return Request(settings: settings, protectCurrent: model.isLocked || model.countdown.inProgress,
                       refresh: refresh)
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $presented) { options }
            .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged).receive(on: RunLoop.main)) { _ in
                if model.syncEnabled { refresh = UUID() }
            }
            .onReceive(NotificationCenter.default.publisher(
                for: NSUbiquitousKeyValueStore.didChangeExternallyNotification
            ).receive(on: RunLoop.main)) { _ in
                if model.syncEnabled { refresh = UUID() }
            }
            .onChange(of: model.syncEnabled, initial: true) { _, enabled in
                if enabled { NSUbiquitousKeyValueStore.default.synchronize() }
            }
            .task(id: request) { [request] in
                guard let request else { return }
                // A settings edit, a foreground transition or an iCloud change
                // cancels this attempt and starts a fresh one with current input.
                while !Task.isCancelled {
                    status = "Syncing…"
                    do {
                        let deferred = try await model.sync(request.settings)
                        status = deferred ? "Changes to this countdown will wait until it ends and is unlocked."
                            : "Last synced at " + Date().formatted(date: .omitted, time: .shortened)
                        return
                    } catch {
                        guard !Task.isCancelled else { return }
                        status = message(for: error)
                        guard model.syncEnabled else { return }
                        let cloudError = error as? CKError
                        let delay = cloudError?.retryAfterSeconds ?? (cloudError?.code == .serverRecordChanged ? 2 : 60)
                        try? await Task.sleep(for: .seconds(max(1, delay)))
                    }
                }
            }
    }

    private var options: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Sync with iCloud", isOn: Binding(get: { model.syncEnabled }, set: setEnabled))
                        .disabled(connecting)
                } footer: {
                    Text("Share saved timers, background photos, Show countdown and Keep screen awake across devices using this Apple Account. Each device keeps its own countdown, child lock, PIN and alerts.")
                }
                Section {
                    if model.syncEnabled {
                        Button("Sync Now") { refresh = UUID() }
                    }
                    if !status.isEmpty {
                        Text(status).font(.callout).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Existing custom timers are combined. The first device supplies the display settings. Turning sync off keeps your copies here and in iCloud.")
                }
            }
            .navigationTitle("iCloud Sync")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { presented = false } }
            }
        }
    }

    private func setEnabled(_ enabled: Bool) {
        guard enabled else {
            model.disableSync()
            status = ""
            return
        }
        connecting = true
        status = "Checking iCloud…"
        Task { @MainActor in
            defer { connecting = false }
            do {
                let owner = try await TimerCloud.account()
                try model.enableSync(owner: owner)
            } catch {
                status = message(for: error)
            }
        }
    }

    private func message(for error: Error) -> String {
        switch error {
        case TimerCloud.Failure.differentAccount:
            return "Sign in to the original Apple Account to sync this library."
        case TimerCloud.Failure.removedLibrary:
            return "The iCloud library was removed. Turn sync on again to upload the timers on this device."
        case TimerCloud.Failure.unreadableLibrary:
            return "Couldn’t read the saved timers in iCloud. Your local timers are safe."
        case let cloudError as CKError where cloudError.code == .notAuthenticated:
            return "Sign in to iCloud and allow access for Custom Sand Timer."
        case let cloudError as CKError where cloudError.code == .quotaExceeded:
            return "Free up some iCloud storage to continue syncing."
        default:
            return model.syncEnabled ? "Saved on this device. Sync will retry automatically."
                : "Couldn’t connect. Check your internet connection and iCloud settings, then try again."
        }
    }
}
