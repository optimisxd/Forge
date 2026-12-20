import ActivityKit
import WidgetKit
import SwiftUI

/// Séance en cours : écran verrouillé + Dynamic Island. Un tap rouvre la séance.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenWorkoutView(context: context)
                .activityBackgroundTint(WTheme.bg.opacity(0.92))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "forge://workout"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.attributes.sessionName).lineLimit(1)
                    } icon: {
                        Image(systemName: "dumbbell.fill").foregroundStyle(WTheme.accent)
                    }
                    .font(.caption.bold())
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    MainTimer(state: context.state, start: context.attributes.startDate)
                        .font(.title3.bold())
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.exercise)
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        HStack {
                            Text(context.state.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(context.state.doneSets)/\(context.state.totalSets) séries")
                                .font(.caption.bold())
                        }
                        ProgressView(value: context.state.progress)
                            .tint(WTheme.accent)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: modeIcon(context.state))
                    .foregroundStyle(WTheme.accent)
            } compactTrailing: {
                MainTimer(state: context.state, start: context.attributes.startDate)
                    .font(.caption.bold())
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: modeIcon(context.state))
                    .foregroundStyle(WTheme.accent)
            }
            .widgetURL(URL(string: "forge://workout"))
            .keylineTint(WTheme.accent)
        }
    }
}

private func modeIcon(_ s: WorkoutActivityAttributes.ContentState) -> String {
    if s.holdStart != nil { return "stopwatch.fill" }
    if let r = s.restEnd, r > .now { return "timer" }
    return "dumbbell.fill"
}

/// Chrono principal : repos restant, minuteur de gainage, sinon durée de la séance.
private struct MainTimer: View {
    let state: WorkoutActivityAttributes.ContentState
    let start: Date

    var body: some View {
        Group {
            if let holdStart = state.holdStart {
                if let end = state.holdEnd, end > .now, holdStart < end {
                    Text(timerInterval: holdStart...end, countsDown: true)
                } else {
                    Text(holdStart, style: .timer)
                }
            } else if let end = state.restEnd, end > .now {
                Text(timerInterval: Date.now...end, countsDown: true)
            } else {
                Text(start, style: .timer)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .foregroundStyle(state.restEnd != nil || state.holdStart != nil ? WTheme.accent2 : Color.white)
    }
}

private struct LockScreenWorkoutView: View {
    let context: ActivityViewContext<WorkoutActivityAttributes>

    private var modeLabel: String {
        if context.state.holdStart != nil { return "Minuteur" }
        if let r = context.state.restEnd, r > .now { return "Repos" }
        return "Séance"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: modeIcon(context.state))
                    .font(.title2.bold())
                    .foregroundStyle(.black)
                    .frame(width: 44, height: 44)
                    .background(WTheme.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.exercise)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(context.state.detail)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(modeLabel)
                        .font(.caption2.bold())
                        .foregroundStyle(.white.opacity(0.6))
                    MainTimer(state: context.state, start: context.attributes.startDate)
                        .font(.title2.bold())
                        .frame(maxWidth: 90, alignment: .trailing)
                }
            }
            HStack(spacing: 8) {
                ProgressView(value: context.state.progress)
                    .tint(WTheme.accent)
                Text("\(context.state.doneSets)/\(context.state.totalSets)")
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.8))
                Text("·").foregroundStyle(.white.opacity(0.4))
                Text(context.attributes.startDate, style: .timer)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: 56, alignment: .trailing)
            }
        }
        .padding(16)
    }
}
