import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var model = TimerModel()
    @State private var showTimers = false
    @State private var showSync = false
    @State private var editTimer = false
    @State private var chooseChildLock = false
    @State private var showChildLock = false
    @State private var confirmReset = false
    @State private var permissionDenied = false
    @AppStorage("showTime") private var showTime = true
    @AppStorage("stayAwake") private var stayAwake = true
    @AppStorage(TimerStorage.alertKey) private var alertOnFinish = false
    @AppStorage(TimerStorage.actionKey, store: TimerStorage.defaults) private var widgetAction: Data?

    private var running: Bool { model.countdown.deadline != nil }

    var body: some View {
        GeometryReader { proxy in
            let large = proxy.size.width >= 700 && proxy.size.height >= 560
            let inset: CGFloat = large ? 32 : 16
            VStack(spacing: 0) {
                if !model.isLocked {
                    toolbar
                        .padding(.horizontal, inset)
                        .padding(.top, large ? 12 : 4)
                }
                clock
                    .padding(.horizontal, inset)
                    .padding(.bottom, large ? 32 : 12)
            }
            // Keep the gesture in the physical bottom-left corner in both layout directions.
            .overlay(alignment: layoutDirection == .rightToLeft ? .bottomTrailing : .bottomLeading) {
                if model.isLocked {
                    UnlockCorner {
                        if model.childLock == .pin {
                            showChildLock = true
                        } else {
                            model.setChildLock(nil)
                        }
                    }
                }
            }
            .background {
                ZStack {
                    SceneImage(backdrop: model.current.backdrop)
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.43), location: 0),
                        .init(color: .black.opacity(0.08), location: 0.39),
                        .init(color: .clear, location: 0.56),
                        .init(color: .black.opacity(0.55), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea()
            }
        }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .modifier(TimerSync(model: model, showTime: showTime, stayAwake: stayAwake,
                            editing: editTimer || model.editingTimer, presented: $showSync))
        .sheet(isPresented: $showTimers) { TimerLibrary(model: model) }
        .sheet(isPresented: $editTimer) {
            TimerEditor(model: model, timer: model.current) { editTimer = false }
        }
        .alert("Child lock", isPresented: $chooseChildLock) {
            Button(model.lockActionTitle) { model.setChildLock(.hold) }
            Button("Use a PIN…") { showChildLock = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Hide the controls in the app and widget. Hold the bottom-left corner for three seconds to unlock. For extra protection, you can require a PIN too.")
        }
        .sheet(isPresented: $showChildLock) {
            ChildLockView(model: model)
        }
        .alert("Reset this timer?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { model.reset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All the sand will return to the top.")
        }
        .alert("Finish alerts are off", isPresented: $permissionDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow notifications in Settings to receive a sound and an alert when the timer finishes.")
        }
        .onChange(of: model.current.backdrop.photoID, initial: true) { _, id in
            WidgetArtwork.syncPhoto(id: id)
        }
        .onChange(of: widgetAction) { _, _ in model.syncFromWidget() }
        .onChange(of: model.countdown) { _, value in
            // Let a notification that's already due be delivered.
            if alertOnFinish && value != .finished { FinishAlert.update(deadline: value.deadline) }
        }
        .onChange(of: alertOnFinish, initial: true) { previous, enabled in
            TimerStorage.defaults.set(enabled, forKey: TimerStorage.alertKey)
            if previous != enabled {
                FinishAlert.update(deadline: enabled ? model.countdown.deadline : nil)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            model.syncFromWidget()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.syncFromWidget() }
        }
        .onChange(of: stayAwake && running && scenePhase == .active, initial: true) { _, enabled in
            UIApplication.shared.isIdleTimerDisabled = enabled
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button { showTimers = true } label: {
                Label("Timers", systemImage: "square.grid.2x2.fill")
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .glassControl()
            }
            Spacer(minLength: 0)
            Button { editTimer = true } label: {
                Label("Edit", systemImage: "slider.horizontal.3")
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .glassControl()
            }
            .accessibilityLabel("Edit duration, name and background")
            Menu {
                Toggle(isOn: $showTime) { Label("Show countdown", systemImage: "timer") }
                Toggle(isOn: $stayAwake) { Label("Keep screen awake", systemImage: "display") }
                Toggle(isOn: Binding(get: { alertOnFinish }, set: setAlert)) {
                    Label("Alert when finished", systemImage: "bell")
                }
                Divider()
                Button { showSync = true } label: {
                    Label("iCloud Sync", systemImage: "icloud")
                }
                Button { chooseChildLock = true } label: {
                    Label("Child lock", systemImage: "lock.fill")
                }
                Divider()
                if let policy = URL(string: "https://github.com/HelixEvo/custom-sand-timer/blob/main/PRIVACY.md") {
                    Link(destination: policy) {
                        Label("Privacy policy", systemImage: "hand.raised.fill")
                    }
                }
                if let support = URL(string: "https://github.com/HelixEvo/custom-sand-timer/blob/main/SUPPORT.md") {
                    Link(destination: support) {
                        Label("Get support", systemImage: "questionmark.circle")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 46, height: 46)
                    .glassControl()
            }
            .accessibilityLabel("Timer options")
        }
        .font(.headline)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .buttonStyle(.plain)
    }

    private func setAlert(_ enabled: Bool) {
        guard enabled else { alertOnFinish = false; return }
        Task {
            let granted = await FinishAlert.requestPermission()
            alertOnFinish = granted
            permissionDenied = !granted
        }
    }

    private var clock: some View {
        let duration = TimeInterval(model.current.seconds)
        // The grain stream has its own 24 Hz clock. Larger intervals need fewer redraws of the pile.
        let interval = min(0.25, max(0.05, duration / 2000))
        return TimelineView(.animation(minimumInterval: interval, paused: !running || scenePhase != .active)) { _ in
            let remaining = model.remaining
            TimerFace(name: model.current.name, state: model.countdown,
                      remaining: remaining, progress: 1 - remaining / duration,
                      showTime: showTime, isLocked: model.isLocked, toggle: model.toggle, reset: {
                if model.countdown.inProgress { confirmReset = true } else { model.reset() }
            })
            .onChange(of: remaining == 0, initial: true) { _, ended in
                if ended && scenePhase == .active { model.syncFromWidget() }
            }
        }
    }
}

/// An invisible target keeps the locked timer free of buttons. Letting go or
/// moving out of the gesture cancels the ring without changing the timer.
private struct UnlockCorner: View {
    let unlock: () -> Void
    @GestureState private var pressing = false
    private let duration = 3.0

    var body: some View {
        ZStack {
            Color.clear
            if pressing {
                Circle().fill(.black.opacity(0.45))
                Circle().strokeBorder(.white.opacity(0.3), lineWidth: 4)
                HoldProgress(duration: duration)
                Image(systemName: "lock.fill")
            }
        }
        .frame(width: 52, height: 52)
        .frame(width: 96, height: 96)
        .contentShape(Rectangle())
        .gesture(LongPressGesture(minimumDuration: duration, maximumDistance: 30)
            .updating($pressing) { value, state, _ in state = value }
            .onEnded { _ in unlock() })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Unlock timer controls")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { unlock() }
    }
}

private struct HoldProgress: View {
    let duration: TimeInterval
    @State private var progress: CGFloat = 0

    var body: some View {
        Circle().inset(by: 2).trim(from: 0, to: progress)
            .stroke(.tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .onAppear { withAnimation(.linear(duration: duration)) { progress = 1 } }
    }
}

private struct TimerFace: View {
    let name: String
    let state: Countdown
    let remaining: TimeInterval
    let progress: Double
    let showTime: Bool
    let isLocked: Bool
    let toggle: () -> Void
    let reset: () -> Void

    private var finished: Bool { remaining <= 0 }
    private var running: Bool { state.deadline != nil && !finished }
    private var paused: Bool { !running && state.inProgress && !finished }
    private var seconds: Int { Int(ceil(remaining)) }
    private var timeText: String {
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let compact = size.height < 485 && size.width > size.height
            let wide = !compact && size.width > size.height * 1.12
            let large = min(size.width, size.height) > 560
            let tall = size.height > size.width * 1.10
            let width = size.width * (wide ? 0.57 : large && !tall ? 0.76 : 1)
            let gap: CGFloat = large ? 16 : 8
            let controlHeight: CGFloat = isLocked ? 0 : (large ? 68 : 56) + gap
            let labelHeight: CGFloat = large ? 234 : 156
            if compact {
                HStack(spacing: 8) {
                    VStack(spacing: gap) {
                        title(large: false)
                        readout(large: false)
                        if !isLocked { controls(large: false) }
                    }
                    .frame(maxWidth: .infinity)
                    dial(size: min(size.width * 0.43, max(100, size.height - 10)))
                }
                .frame(maxHeight: .infinity)
            } else {
                VStack(spacing: gap) {
                    if !tall { Spacer(minLength: 0) }
                    title(large: large)
                        .padding(.top, tall ? gap : 0)
                    if tall { Spacer(minLength: 0) }
                    dial(size: max(110, min(width * 0.93, size.height * (tall ? 0.52 : 1),
                                            size.height - labelHeight - controlHeight)))
                    readout(large: large)
                    if !isLocked { controls(large: large) }
                    if !tall { Spacer(minLength: 0) }
                }
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: wide || (large && !tall) ? .trailing : .center)
            }
        }
    }

    private func title(large: Bool) -> some View {
        Text(name)
            .font(.system(size: large ? 54 : 36, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .shadow(color: .black.opacity(0.6), radius: 8, y: 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func dial(size: CGFloat) -> some View {
        let line = max(4, size * 0.014)
        return ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .opacity(0.65)
                .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.12), .clear, .black.opacity(0.14)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: .black.opacity(0.2), radius: size * 0.045, y: 6)
            Circle().strokeBorder(.white.opacity(0.29), lineWidth: line)
            if progress > 0 {
                Circle().inset(by: line / 2).trim(from: 0, to: progress)
                    .stroke(.tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            HourglassView(progress: progress, running: running)
                .frame(width: size * 0.64, height: size * 0.87)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time remaining")
        .accessibilityValue(Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))
    }

    private func readout(large: Bool) -> some View {
        VStack(spacing: 0) {
            if finished {
                Label("Time’s up!", systemImage: "checkmark.circle.fill")
                    .font(.system(size: large ? 44 : 30, weight: .bold, design: .rounded))
            } else {
                if paused {
                    Text("Paused").font(.headline)
                }
                if showTime {
                    Text(timeText)
                        .font(.system(size: large ? 68 : 46, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .accessibilityHidden(true)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.45)
        .shadow(color: .black.opacity(0.7), radius: 8, y: 2)
    }

    private func controls(large: Bool) -> some View {
        let height: CGFloat = large ? 68 : 56
        return HStack(spacing: 12) {
            if state != .ready {
                Button(action: reset) {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: height, height: height)
                        .glassControl()
                }
                .accessibilityLabel("Reset timer")
            }
            Button(action: toggle) {
                Label(finished ? "Again" : running ? "Pause" : paused ? "Resume" : "Start",
                      systemImage: running ? "pause.fill" : "play.fill")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: large ? 230 : 180, minHeight: height)
                    .foregroundStyle(Color(red: 0.02, green: 0.17, blue: 0.20))
                    .background(.tint, in: Capsule())
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
            }
        }
        .font(.system(size: large ? 25 : 21, weight: .bold, design: .rounded))
        .buttonStyle(.plain)
    }
}

private extension View {
    func glassControl() -> some View {
        background(.black.opacity(0.36), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.3), lineWidth: 1))
            .contentShape(Capsule())
    }
}
