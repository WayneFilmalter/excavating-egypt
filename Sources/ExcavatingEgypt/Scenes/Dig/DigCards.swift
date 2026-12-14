import SwiftUI
import GameCore

/// First arrival at a site: who, where, when, and the mentor's journal.
struct IntroCard: View {
    let site: SiteSpec
    let controller: Bool
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 10) {
                Text("New excavation").font(Theme.label(12)).foregroundStyle(Theme.inkSoft).textCase(.uppercase)
                Text(site.name).font(Theme.title(30))
                if let ancient = site.ancientName, !ancient.isEmpty {
                    Text(ancient).font(Theme.body(15)).italic().foregroundStyle(Theme.inkSoft)
                }
                HStack(spacing: 12) {
                    if !site.era.isEmpty { Label(site.era, systemImage: "hourglass") }
                    if !site.modernLocation.isEmpty { Label(site.modernLocation, systemImage: "mappin.and.ellipse") }
                }
                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !site.intro.isEmpty { Text(site.intro).font(Theme.body(15)) }
                        if !site.journal.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("From the field journal", systemImage: "book.closed.fill")
                                    .font(Theme.label(12)).foregroundStyle(Theme.lapis)
                                Text(site.journal).font(Theme.body(14)).italic()
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrusDark.opacity(0.6)))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 320)
                HStack {
                    Spacer()
                    Button(action: dismiss) {
                        HStack(spacing: 8) {
                            Text("Start digging")
                            Text(DigKeys.glyph(.confirm, controller: controller)).font(Theme.label(11)).opacity(0.7)
                        }
                    }
                    .buttonStyle(GameButtonStyle())
                }
            }
            .panel(padding: 24)
            .frame(maxWidth: 560)
        }
    }
}

/// Shown after any lift.
struct LiftCardView: View {
    let card: DigLiftCard
    let controller: Bool
    let tent: () -> Void
    let dismiss: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 10) {
                if card.isHeadline {
                    Text("Headline find!")
                        .font(Theme.label(12)).textCase(.uppercase)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(Theme.gold))
                }
                Text("Recovered").font(Theme.label(12)).foregroundStyle(Theme.inkSoft).textCase(.uppercase)
                Text(card.name).font(Theme.title(26)).multilineTextAlignment(.center)
                if !card.dateText.isEmpty {
                    Text(card.dateText).font(Theme.body(14)).foregroundStyle(Theme.inkSoft)
                }
                HStack(spacing: 8) {
                    Text("Condition").font(Theme.label(12))
                    MeterBar(value: card.condition, color: card.condition > 0.7 ? Theme.good : (card.condition > 0.45 ? Theme.gold : Theme.carnelian), height: 8)
                        .frame(width: 160)
                    Text("\(Int(card.condition * 100))%").font(Theme.number(13))
                }
                if !card.fact.isEmpty {
                    Text(card.fact)
                        .font(Theme.body(14))
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrusDark.opacity(0.6)))
                }
                Text("Take it to the tent workbench to clean, restore and decipher it.")
                    .font(Theme.label(12)).foregroundStyle(Theme.lapis).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Button(action: tent) {
                        HStack(spacing: 6) {
                            Image(systemName: "tent.fill")
                            Text("To the tent")
                            Text(DigKeys.glyph(.tertiary, controller: controller)).font(Theme.label(10)).opacity(0.7)
                        }
                    }
                    .buttonStyle(GameButtonStyle(kind: .primary))
                    Button(action: dismiss) {
                        HStack(spacing: 6) {
                            Text("Keep digging")
                            Text(DigKeys.glyph(.confirm, controller: controller)).font(Theme.label(10)).opacity(0.7)
                        }
                    }
                    .buttonStyle(GameButtonStyle(kind: .secondary))
                }
            }
            .panel(padding: 22)
            .frame(maxWidth: 460)
            .scaleEffect(shown ? 1 : 0.7)
            .opacity(shown ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.65)) { shown = true } }
        }
    }
}

/// Short, non-blocking first-time tip.
struct TipCard: View {
    let tip: DigTip
    let controller: Bool
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(tip.title, systemImage: "lightbulb.fill").font(Theme.label(13)).foregroundStyle(Theme.lapis)
            Text(tip.text(controller: controller)).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Got it", action: dismiss).buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
            }
        }
        .frame(width: 300)
        .panel(padding: 12)
    }
}

/// Winch mini-game read-out and press-and-hold controls for the mouse.
struct WinchPanel: View {
    let director: DigDirector
    let state: DigWinchState
    let controller: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text("Winching out: \(state.name)").font(Theme.label(15))
            Text(controller ? "Hold A to raise. Left stick / D-pad steadies the swing. Don't knock the sides!"
                            : "Hold Space or the mouse to raise. A / D (or the arrows) steady the swing. Don't knock the sides!")
                .font(Theme.label(11)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Text("Height").font(Theme.label(11)).frame(width: 60, alignment: .leading)
                MeterBar(value: state.height, color: Theme.turquoise, height: 8)
            }
            HStack(spacing: 8) {
                Text("Swing").font(Theme.label(11)).frame(width: 60, alignment: .leading)
                SwayMeter(sway: state.sway)
            }
            HStack(spacing: 8) {
                Text("Handling").font(Theme.label(11)).frame(width: 60, alignment: .leading)
                MeterBar(value: state.handling, color: state.handling > 0.7 ? Theme.good : Theme.carnelian, height: 8)
                Text(state.knocks == 0 ? "No knocks" : "\(state.knocks) knock\(state.knocks == 1 ? "" : "s")")
                    .font(Theme.label(11)).frame(width: 70, alignment: .trailing)
            }
            HStack(spacing: 10) {
                HoldButton(label: "◀ Steady", systemImage: nil) { director.uiSteer = $0 ? -1 : 0 }
                HoldButton(label: "Raise", systemImage: "arrow.up") { director.uiRaiseHeld = $0 }
                HoldButton(label: "Steady ▶", systemImage: nil) { director.uiSteer = $0 ? 1 : 0 }
            }
            Button("Lower it back (\(DigKeys.glyph(.back, controller: controller)))") { director.abortWinch() }
                .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
        }
        .frame(width: 380)
        .panel(padding: 14)
    }
}

private struct SwayMeter: View {
    let sway: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink.opacity(0.18))
                Capsule().fill(sway < 0.6 ? Theme.good : (sway < 0.95 ? Theme.gold : Theme.carnelian))
                    .frame(width: max(6, min(1, sway) * g.size.width))
            }
        }
        .frame(height: 8)
    }
}

/// A button that reports press and release (for hold-to-raise with the mouse).
private struct HoldButton: View {
    let label: String
    let systemImage: String?
    let changed: (Bool) -> Void
    @State private var pressed = false

    var body: some View {
        HStack(spacing: 5) {
            if let s = systemImage { Image(systemName: s) }
            Text(label)
        }
        .font(Theme.label(13))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(pressed ? Theme.gold : Theme.papyrusDark))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1.5))
        .offset(y: pressed ? 2 : 0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !pressed { pressed = true; changed(true) } }
                .onEnded { _ in pressed = false; changed(false) }
        )
        .onDisappear { if pressed { changed(false) } }
    }
}
