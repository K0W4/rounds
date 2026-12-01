import ActivityKit
import Foundation

/// Mirrors the running timer to its Live Activity. Finds activities via `Activity.activities`,
/// so it also works after the app was relaunched.
@MainActor
enum LiveActivityController {
    static func start(_ session: TimerSession) {
        // One timer at a time: end only the activities that existed before this request.
        let previous = Set(Activity<TimerActivityAttributes>.activities.map(\.id))
        Task { await endActivities(ids: previous) }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = TimerActivityAttributes(
            title: session.kind.isAMRAP ? session.kind.logTitle : "Intervalos",
            isAMRAP: session.kind.isAMRAP,
            workStart: session.clock.workStartDate,
            endDate: session.clock.endDate)
        _ = try? Activity.request(attributes: attributes, content: content(for: session), pushType: nil)
    }

    static func update(_ session: TimerSession) {
        let content = content(for: session)
        Task { await updateActivities(content) }
    }

    static func end() {
        Task { await endActivities(ids: nil) }
    }

    // Activities are fetched inside these nonisolated helpers, so no Activity crosses actors.
    private nonisolated static func updateActivities(_ content: ActivityContent<TimerActivityAttributes.ContentState>) async {
        for activity in Activity<TimerActivityAttributes>.activities {
            await activity.update(content)
        }
    }

    /// `ids == nil` ends every activity.
    private nonisolated static func endActivities(ids: Set<String>?) async {
        for activity in Activity<TimerActivityAttributes>.activities where ids?.contains(activity.id) ?? true {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func content(for session: TimerSession) -> ActivityContent<TimerActivityAttributes.ContentState> {
        ActivityContent(state: .init(rounds: session.rounds, isStopped: session.stoppedAt != nil),
                        staleDate: session.clock.endDate.addingTimeInterval(60))
    }
}
