import SwiftUI
import WidgetKit

@main
struct SandTimerWidgets: WidgetBundle {
    var body: some Widget {
        CustomSandTimerWidget()
        SimpleHourglassWidget()
    }
}

private struct CustomSandTimerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CustomSandTimer", provider: TimerTimeline()) { entry in
            TimerWidgetFace(entry: entry, simple: false)
        }
        .configurationDisplayName("Custom Sand Timer")
        .description("See your activity and time remaining. Start, pause or resume right here.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

private struct SimpleHourglassWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CustomSandTimerSimple", provider: TimerTimeline()) { entry in
            TimerWidgetFace(entry: entry, simple: true)
        }
        .configurationDisplayName("Simple Hourglass")
        .description("Just the background, sand and progress ring. Tap to open your timer.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}
