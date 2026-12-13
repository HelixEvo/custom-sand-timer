import SwiftUI
import WidgetKit

struct TimerWidgetFace: View {
    let entry: TimerEntry
    let simple: Bool

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    private var fullColour: Bool { renderingMode == .fullColor && showsBackground }
    private var accent: Color { fullColour ? Color(red: 0.42, green: 0.95, blue: 0.88) : .primary }
    private var ink: Color { fullColour ? .white : .primary }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let wide = size.width > size.height * 1.25
            let small = size.width < 245
            if simple {
                dial(diameter: min(size.width, size.height) * 0.84)
                    .position(x: size.width * (wide ? 0.69 : 0.54), y: size.height * 0.52)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(entry.timer.name)
                    .accessibilityValue(accessibleTime)
                    .privacySensitive()
            } else if wide {
                let large = size.height > 230
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        name(large ? 27 : 17)
                        Spacer(minLength: 1)
                        time(large ? 46 : 30)
                        Spacer(minLength: 1)
                        control(compact: false)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    dial(diameter: min(size.width * 0.40, size.height * 0.81))
                }
                .padding(large ? 24 : 13)
            } else {
                VStack(spacing: 3) {
                    name(small ? 15 : 23)
                    Spacer(minLength: 0)
                    dial(diameter: min(size.width, size.height) * (small ? 0.48 : 0.57))
                    Spacer(minLength: 0)
                    HStack(spacing: 6) {
                        time(small ? 20 : 32)
                        Spacer(minLength: 0)
                        control(compact: small)
                    }
                }
                .padding(small ? 10 : 17)
            }
        }
        .foregroundStyle(ink)
        .containerBackground(for: .widget) {
            if renderingMode == .fullColor {
                ZStack {
                    LinearGradient(colors: [.teal, .indigo], startPoint: .top, endPoint: .bottom)
                    if let image = entry.artwork {
                        GeometryReader { proxy in
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: proxy.size.width, height: proxy.size.height,
                                       alignment: entry.timer.backdrop.photoID == nil ? .leading : .center)
                                .clipped()
                                .privacySensitive(entry.timer.backdrop.photoID != nil)
                        }
                    }
                    if !simple {
                        LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.13), .black.opacity(0.65)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                }
            }
        }
    }

    private func name(_ size: CGFloat) -> some View {
        Text(entry.timer.name)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.64)
            .shadow(color: .black.opacity(0.38), radius: 3, y: 1)
            .privacySensitive()
    }

    private var accessibleTime: Text {
        if let interval = entry.interval {
            return Text(timerInterval: interval, countsDown: true)
        }
        if entry.countdown == .finished { return Text("Time’s up!") }
        let duration = Duration.seconds(Int(ceil(entry.remaining))).formatted(.units(width: .wide))
        if case .paused = entry.countdown { return Text("Paused, \(duration) remaining") }
        return Text("\(duration) remaining")
    }

    private func time(_ size: CGFloat) -> some View {
        Group {
            if let interval = entry.interval {
                Text(timerInterval: interval, countsDown: true)
            } else if entry.countdown == .finished {
                Text("Time’s up!")
            } else {
                let seconds = Int(ceil(entry.remaining))
                Text(Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond)))
                    .accessibilityLabel(accessibleTime)
            }
        }
        .font(.system(size: size, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.52)
        .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
    }

    @ViewBuilder
    private func control(compact: Bool) -> some View {
        if entry.isLocked {
            Image(systemName: "lock.fill")
                .font(.headline)
                .frame(width: 34, height: 34)
                .accessibilityLabel("Child lock is on")
        } else if let revision = entry.revision {
            let action = entry.countdown.actionTitle
            Button(intent: ToggleSandTimer(revision: revision, action: action)) {
                HStack(spacing: 5) {
                    Image(systemName: entry.interval == nil ? "play.fill" : "pause.fill")
                    if !compact { Text(action).lineLimit(1).minimumScaleFactor(0.7) }
                }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(fullColour ? Color(red: 0.01, green: 0.18, blue: 0.2) : ink)
                .frame(width: compact ? 34 : 100, height: compact ? 34 : 37)
                .background(fullColour ? accent : Color.primary.opacity(0.15), in: Capsule())
                .contentShape(Capsule())
                .widgetAccentable()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(action)
        } else {
            Text("Open app").font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private func dial(diameter: CGFloat) -> some View {
        let line = diameter * 0.035
        return ZStack {
            Circle().fill(.black.opacity(fullColour ? 0.32 : 0.1))
            if let interval = entry.interval {
                // A system timer gauge can advance between sand snapshots.
                ProgressView(timerInterval: interval, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(accent)
                .frame(width: 44, height: 44)
                .scaleEffect(diameter / 44)
                .widgetAccentable()
            } else {
                Circle().strokeBorder(ink.opacity(0.35), lineWidth: line)
                if entry.progress > 0 {
                    Circle().inset(by: line / 2).trim(from: 0, to: entry.progress)
                        .stroke(accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .widgetAccentable()
                }
            }
            HourglassView(progress: entry.progress, running: entry.interval != nil)
                .frame(width: diameter * 0.60, height: diameter * 0.82)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(!simple)
    }
}
