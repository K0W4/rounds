import Foundation
import SwiftData

/// One weigh-in. Synced to iCloud like `WorkoutLog`: defaults or optionals only, no unique attributes.
/// Personal data: lives only in SwiftData on the device, never in the repo.
@Model
final class BodyMeasurement {
    var date: Date = Date.distantPast
    var weightKg: Double = 0
    var waistCm: Double?

    init(date: Date, weightKg: Double, waistCm: Double?) {
        self.date = date
        self.weightKg = weightKg
        self.waistCm = waistCm
    }
}
