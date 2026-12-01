import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            // System background and text colors: readable on light and dark Lock Screens.
            TimerActivityView(context: context)
                .activitySystemActionForegroundColor(.orange)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.title).font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.attributes.isAMRAP { Text("\(context.state.rounds) rounds").font(.headline) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        RemainingText(context: context).font(.largeTitle.bold().monospacedDigit())
                        Spacer()
                        AddRoundButton(context: context)
                    }
                }
            } compactLeading: {
                RemainingText(context: context).monospacedDigit().frame(maxWidth: 56)
            } compactTrailing: {
                CompactBadge(context: context)
            } minimal: {
                CompactBadge(context: context)
            }
            .keylineTint(.orange)
        }
        .supplementalActivityFamilies([.small])
    }
}

struct TimerActivityView: View {
    let context: ActivityViewContext<TimerActivityAttributes>
    @Environment(\.activityFamily) private var family

    var body: some View {
        if family == .small {
            // Apple Watch Smart Stack: fixed short height, so one line of info + one button.
            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    RemainingText(context: context)
                        .font(.headline.monospacedDigit())
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if context.attributes.isAMRAP {
                        Text("\(context.state.rounds)")
                            .font(.title3.bold())
                            .foregroundStyle(.orange)
                    }
                }
                AddRoundButton(context: context)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 8)
        } else {
            HStack {
                VStack(alignment: .leading) {
                    Text(context.attributes.title).font(.headline)
                    RemainingText(context: context)
                        .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                }
                Spacer()
                if context.attributes.isAMRAP {
                    Text("\(context.state.rounds)")
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .foregroundStyle(.orange)
                    AddRoundButton(context: context)
                }
            }
            .padding()
        }
    }
}

struct RemainingText: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        if context.state.isStopped {
            Text("Parado")
        } else {
            Text(timerInterval: context.attributes.workStart...context.attributes.endDate, countsDown: true)
        }
    }
}

/// "+1 round" for running AMRAPs; nothing for intervals or a stopped timer.
struct AddRoundButton: View {
    let context: ActivityViewContext<TimerActivityAttributes>
    @Environment(\.activityFamily) private var family

    var body: some View {
        if context.attributes.isAMRAP && !context.state.isStopped {
            Button(intent: AddRoundIntent()) {
                Label("Round", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: family == .small ? .infinity : nil)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            // Apple Watch double tap (index + thumb) presses this button in the Smart Stack.
            .handGestureShortcut(.primaryAction)
            .accessibilityLabel("Mais um round")
        }
    }
}

struct CompactBadge: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        if context.attributes.isAMRAP {
            Text("\(context.state.rounds)").foregroundStyle(.orange)
        } else {
            Image(systemName: "figure.run").foregroundStyle(.orange)
        }
    }
}

// Xcode previews: see every layout without running a timer.
extension TimerActivityAttributes {
    fileprivate static let previewCindy = TimerActivityAttributes(
        title: "Cindy", isAMRAP: true, workStart: .now, endDate: .now.addingTimeInterval(1200))
}

#Preview("Tela bloqueada", as: .content, using: TimerActivityAttributes.previewCindy) {
    TimerLiveActivity()
} contentStates: {
    TimerActivityAttributes.ContentState(rounds: 0, isStopped: false)
    TimerActivityAttributes.ContentState(rounds: 7, isStopped: false)
}

#Preview("Ilha expandida", as: .dynamicIsland(.expanded), using: TimerActivityAttributes.previewCindy) {
    TimerLiveActivity()
} contentStates: {
    TimerActivityAttributes.ContentState(rounds: 7, isStopped: false)
}

#Preview("Ilha compacta", as: .dynamicIsland(.compact), using: TimerActivityAttributes.previewCindy) {
    TimerLiveActivity()
} contentStates: {
    TimerActivityAttributes.ContentState(rounds: 7, isStopped: false)
}
