import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            TimerActivityView(context: context)
                .activityBackgroundTint(.black)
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
            // Apple Watch Smart Stack.
            VStack(spacing: 4) {
                RemainingText(context: context).font(.title3.bold().monospacedDigit())
                if context.attributes.isAMRAP { Text("\(context.state.rounds) rounds") }
                AddRoundButton(context: context)
            }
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
            .foregroundStyle(.white)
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

    var body: some View {
        if context.attributes.isAMRAP && !context.state.isStopped {
            Button(intent: AddRoundIntent()) {
                Label("+1", systemImage: "plus").font(.headline)
            }
            .tint(.orange)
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
