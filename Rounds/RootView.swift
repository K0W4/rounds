import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Hoje", systemImage: "figure.strengthtraining.functional") {
                // Re-renders every minute so the day flips at midnight while the app is open.
                TimelineView(.everyMinute) { context in
                    TodayView(date: context.date)
                }
            }
            Tab("Histórico", systemImage: "chart.line.uptrend.xyaxis") {
                ContentUnavailableView("Em breve", systemImage: "chart.line.uptrend.xyaxis",
                                       description: Text("O histórico chega no M4."))
            }
            Tab("Peso", systemImage: "scalemass") {
                ContentUnavailableView("Em breve", systemImage: "scalemass",
                                       description: Text("O registro de peso chega no M4."))
            }
        }
        .tint(.orange)
    }
}

#Preview {
    RootView()
}
