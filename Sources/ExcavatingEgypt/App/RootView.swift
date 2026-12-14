import SwiftUI
import GameCore

/// Top-level layout: the current screen, the HUD bar across the top, and overlays.
struct RootView: View {
    @State private var app = AppModel.shared
    @State private var started = false

    var body: some View {
        ZStack(alignment: .top) {
            Theme.night.ignoresSafeArea()

            Group {
                switch app.screen {
                case .dig: DigScreen()
                case .tent: TentScreen()
                case .museum: MuseumScreen()
                case .map: MapScreen()
                }
            }
            .padding(.top, HUDBar.height)

            HUDBar()

            if let toast = app.toast {
                Text(toast)
                    .font(Theme.label(14))
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.ink.opacity(0.88)))
                    .foregroundStyle(Theme.papyrus)
                    .padding(.top, HUDBar.height + 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            if let report = app.offlineReport {
                OfflineReportView(report: report) { app.offlineReport = nil }
            }

            if app.isPaused {
                PauseMenu()
            }
        }
        .animation(.easeOut(duration: 0.2), value: app.toast)
        .onAppear {
            guard !started else { return }
            started = true
            app.start()
        }
    }
}

/// Bar across the top: money, knowledge, where you are, and the four screens.
struct HUDBar: View {
    static let height: CGFloat = 54
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared

    var body: some View {
        let game = app.game
        HStack(spacing: 14) {
            stat(icon: "banknote.fill", text: Format.cash(game.state.cash), tint: Theme.gold)
            stat(icon: "book.fill", text: "\(game.state.knowledge)", tint: Theme.turquoise)
                .help("Knowledge: earned by deciphering, cataloguing and study. Needed for new dig permits.")
            if game.museumIncomePerSecond > 0 {
                stat(icon: "building.columns.fill", text: "+" + Format.cash(game.museumIncomePerSecond) + "/s", tint: Theme.papyrus)
            }

            Spacer(minLength: 8)

            Text(game.currentSite.name)
                .font(Theme.label(13))
                .foregroundStyle(Theme.papyrus.opacity(0.85))
                .lineLimit(1)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                ForEach(Screen.allCases, id: \.self) { s in
                    Button(s.title) { app.go(s) }
                        .buttonStyle(GameButtonStyle(kind: app.screen == s ? .primary : .secondary, compact: true))
                }
            }

            if let name = input.controllerName {
                Label(name, systemImage: "gamecontroller.fill")
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.turquoise)
                    .lineLimit(1)
                    .frame(maxWidth: 160)
                    .help("Controller connected")
            }

            Button { app.isPaused = true } label: { Image(systemName: "gearshape.fill") }
                .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
        }
        .padding(.horizontal, 14)
        .frame(height: HUDBar.height)
        .background(Theme.night.opacity(0.94))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.gold.opacity(0.6)).frame(height: 2) }
    }

    private func stat(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(text).font(Theme.number(16)).foregroundStyle(Theme.papyrus)
                .contentTransition(.numericText())
        }
    }
}

struct OfflineReportView: View {
    let report: OfflineReport
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("While you were away").font(Theme.title(24))
                Text("Your museum stayed open for \(hours(report.secondsCounted)) and took in")
                    .font(Theme.body())
                Text(Format.cash(report.cash)).font(Theme.title(34)).foregroundStyle(Theme.good)
                if report.secondsAway > report.secondsCounted + 60 {
                    Text("A Night Watchman keeps it open longer.").font(Theme.label()).foregroundStyle(Theme.inkSoft)
                }
                Button("Back to work", action: dismiss).buttonStyle(GameButtonStyle())
            }
            .panel(padding: 28)
            .frame(maxWidth: 460)
        }
        .inputHandler("offline.report") { action in
            if action == .confirm || action == .back { dismiss() }
            return true
        }
    }

    private func hours(_ s: Double) -> String {
        s >= 3600 ? String(format: "%.1f hours", s / 3600) : "\(Int(s / 60)) minutes"
    }
}
