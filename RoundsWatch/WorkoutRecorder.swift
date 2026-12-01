import HealthKit
import os

private let log = Logger(subsystem: "com.k0w4.Rounds.watchkitapp", category: "workout")

/// The Health workout behind a Watch timer. While it runs, watchOS keeps the app on screen
/// (wrist down = Always On, wrist up = back in the app). Saved only if the iPhone summary is saved.
@MainActor
final class WorkoutRecorder {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var snapshot: TimerSnapshot?

    func requestAuthorization() {
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
        Task {
            do { try await store.requestAuthorization(toShare: share, read: read) }
            catch { log.error("authorization: \(error.localizedDescription, privacy: .public)") }
        }
    }

    /// Starts once per timer (same start date = same timer) and keeps the latest state for the end.
    func sync(_ snapshot: TimerSnapshot) {
        let isNewTimer = self.snapshot?.startDate != snapshot.startDate
        if isNewTimer, session != nil { finish(save: false) } // a new timer replaced an unclosed one
        self.snapshot = snapshot
        guard isNewTimer else { return }
        do {
            let configuration = snapshot.healthConfiguration
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            self.session = session
            self.builder = builder
            // Work starts after the 3-2-1; never hand HealthKit a future date.
            let start = min(TimerClock(startDate: snapshot.startDate, blocks: snapshot.blocks).workStartDate, .now)
            session.startActivity(with: start)
            Task {
                do { try await builder.beginCollection(at: start) }
                catch { log.error("beginCollection: \(error.localizedDescription, privacy: .public)") }
            }
        } catch {
            log.error("workout session: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The iPhone closed the timer: save (summary saved) or discard.
    // ponytail: if the clear message is lost, the workout runs until the next timer replaces it; add an expiry if it happens.
    func finish(save: Bool) {
        guard let session, let builder else { return }
        let snapshot = self.snapshot
        self.session = nil
        self.builder = nil
        self.snapshot = nil
        session.end()
        Task {
            guard save, let snapshot, let interval = snapshot.workoutInterval else {
                builder.discardWorkout()
                return
            }
            do {
                try await builder.endCollection(at: interval.end)
                if snapshot.kind.isAMRAP { try await builder.addMetadata(["Rounds": snapshot.rounds]) }
                _ = try await builder.finishWorkout()
            } catch {
                log.error("save workout: \(error.localizedDescription, privacy: .public)")
                builder.discardWorkout()
            }
        }
    }
}
