import SwiftUI
import GameCore

/// Button glyphs for the current input device.
enum DigKeys {
    static func glyph(_ a: InputAction, controller: Bool) -> String {
        switch a {
        case .confirm: return controller ? "A" : "Space"
        case .back: return controller ? "B" : "Esc"
        case .secondary: return controller ? "X" : "E"
        case .tertiary: return controller ? "Y" : "T"
        case .toolPrev: return controller ? "LB" : "Q"
        case .toolNext: return controller ? "RB" : "R"
        case .up, .down, .left, .right: return controller ? "D-pad" : "WASD"
        case .zoomIn, .zoomOut: return controller ? "RS" : "Scroll"
        case .pagePrev: return controller ? "LT" : "["
        case .pageNext: return controller ? "RT" : "]"
        case .pause: return controller ? "Menu" : "P"
        }
    }
}

struct DigOverlay: View {
    let director: DigDirector
    let model: DigModel
    @State private var input = InputRouter.shared
    @State private var flash: Double = 0

    var body: some View {
        let hud = model.hud
        let pad = input.usingController
        ZStack {
            // Damage flash.
            RadialGradient(colors: [.clear, Theme.carnelian.opacity(0.9)], center: .center, startRadius: 120, endRadius: 700)
                .opacity(flash)
                .allowsHitTesting(false)

            PopupLayer(popups: model.popups)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    TargetPanel(target: hud.target, selectedGentle: hud.selectedGentle)
                    Spacer(minLength: 8)
                    if let text = model.damageText {
                        Text(text)
                            .font(Theme.label(14))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(Theme.carnelian))
                            .transition(.scale.combined(with: .opacity))
                            .allowsHitTesting(false)
                        Spacer(minLength: 8)
                    }
                    TrenchPanel(director: director, hud: hud, controller: pad, busy: model.busyLifting)
                }
                .padding(12)

                Spacer()

                if let w = model.winch {
                    WinchPanel(director: director, state: w, controller: pad)
                        .padding(.bottom, 12)
                }

                HStack(alignment: .bottom) {
                    if let tip = model.tip {
                        TipCard(tip: tip, controller: pad) { director.dismissTip() }
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                    Spacer()
                    if model.hoverTent {
                        Label("Expedition tent: click to go inside", systemImage: "tent.fill")
                            .font(Theme.label(13))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Capsule().fill(Theme.papyrus))
                            .foregroundStyle(Theme.ink)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                if model.winch == nil {
                    HintsRow(hud: hud, controller: pad)
                        .padding(.bottom, 6)
                    ToolBelt(director: director, tools: hud.tools, controller: pad)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                }
            }

            if let site = model.introSite {
                IntroCard(site: site, controller: pad) { director.dismissIntro() }
            }
            if let card = model.liftCard {
                LiftCardView(card: card, controller: pad,
                             tent: { director.dismissCard(); director.openTent() },
                             dismiss: { director.dismissCard() })
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.damageText)
        .animation(.easeOut(duration: 0.25), value: model.tip)
        .onChange(of: model.damageFlash) { _, _ in
            flash = 0.55
            withAnimation(.easeOut(duration: 0.6)) { flash = 0 }
        }
    }
}

// MARK: - Popups

private struct PopupLayer: View {
    let popups: [DigPopup]
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(popups) { p in
                PopupLabel(popup: p)
                    .position(x: p.point.x, y: p.point.y)
            }
        }
    }
}

private struct PopupLabel: View {
    let popup: DigPopup
    @State private var up = false
    @State private var gone = false

    var body: some View {
        Text(popup.text)
            .font(Theme.number(popup.big ? 20 : 16))
            .foregroundStyle(popup.color)
            .shadow(color: .black.opacity(0.85), radius: 0, x: 1.5, y: 1.5)
            .shadow(color: .black.opacity(0.5), radius: 3)
            .scaleEffect(up ? 1 : 0.6)
            .offset(y: up ? -46 : 0)
            .opacity(gone ? 0 : 1)
            .fixedSize()
            .onAppear {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { up = true }
                withAnimation(.easeIn(duration: 0.35).delay(0.75)) { gone = true }
            }
    }
}

// MARK: - Target read-out

private struct TargetPanel: View {
    let target: DigTargetInfo
    let selectedGentle: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let m = target.material {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(hex: MaterialFeel.of(m).color))
                        .frame(width: 18, height: 18)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.ink.opacity(0.4)))
                    Text(m.displayName).font(Theme.label(15))
                    Spacer(minLength: 4)
                    Text("Layer \(max(1, target.originalDepth - target.layersLeft + 1)) · \(target.layersLeft) left")
                        .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                }
                MeterBar(value: target.hpFraction, color: Theme.carnelian, height: 7)
            } else if target.artifact == nil {
                Text("Cleared to the floor").font(Theme.label(14)).foregroundStyle(Theme.inkSoft)
            }
            if target.hint > 0 && target.material != nil {
                Label(target.hint == 2 ? "Disturbed soil: a find lies right below!" : "Disturbed soil: something is close by",
                      systemImage: "exclamationmark.circle.fill")
                    .font(Theme.label(12))
                    .foregroundStyle(target.hint == 2 ? Theme.carnelian : Theme.inkSoft)
                if !selectedGentle {
                    Text("Switch to a gentle tool here.").font(Theme.label(11)).foregroundStyle(Theme.carnelian)
                }
            }
            if let a = target.artifact {
                Divider()
                Text(a.name).font(Theme.label(14)).lineLimit(2)
                HStack(spacing: 6) {
                    Text("Exposed").font(Theme.label(11)).frame(width: 64, alignment: .leading)
                    MeterBar(value: a.exposure, color: Theme.gold, height: 7)
                    Text("\(Int(a.exposure * 100))%").font(Theme.number(11)).frame(width: 36, alignment: .trailing)
                }
                HStack(spacing: 6) {
                    Text("Condition").font(Theme.label(11)).frame(width: 64, alignment: .leading)
                    MeterBar(value: a.condition, color: a.condition > 0.7 ? Theme.good : (a.condition > 0.45 ? Theme.gold : Theme.carnelian), height: 7)
                    Text("\(Int(a.condition * 100))%").font(Theme.number(11)).frame(width: 36, alignment: .trailing)
                }
            }
        }
        .frame(width: 260, alignment: .leading)
        .panel(padding: 12)
        .allowsHitTesting(false)
    }
}

// MARK: - Trench panel (progress, lift, new trench)

private struct TrenchPanel: View {
    let director: DigDirector
    let hud: DigHUD
    let controller: Bool
    let busy: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack(spacing: 8) {
                Text(hud.trench == 0 ? "Main trench" : "Trench \(hud.trench + 1)").font(Theme.label(13))
                Text("\(Int(hud.progress * 100))% cleared").font(Theme.number(13)).foregroundStyle(Theme.inkSoft)
            }
            MeterBar(value: hud.progress, color: Theme.turquoise, height: 7).frame(width: 190)
            HStack(spacing: 10) {
                if hud.artifactsLeft > 0 {
                    Label("\(hud.artifactsLeft) find\(hud.artifactsLeft == 1 ? "" : "s") buried", systemImage: "sparkles")
                }
                if hud.crew > 0 {
                    Label("Crew of \(hud.crew)", systemImage: "person.3.fill")
                }
            }
            .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)

            if let a = hud.target.artifact, a.canLift, !busy {
                Button { director.secondaryAction() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.circle.fill")
                        Text(a.big ? "Winch it out" : "Lift it out")
                        Text(DigKeys.glyph(.secondary, controller: controller)).font(Theme.label(10)).opacity(0.7)
                    }
                }
                .buttonStyle(GameButtonStyle(kind: .primary))
            }
            if hud.canOpenTrench {
                if hud.headlineRecovered {
                    Text("Headline find recovered: this site is complete.\nA fresh trench still holds small finds.")
                        .font(Theme.label(11)).foregroundStyle(Theme.good).multilineTextAlignment(.trailing)
                }
                Button { director.openNewTrench() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.dashed")
                        Text("Open new trench")
                        Text(DigKeys.glyph(.secondary, controller: controller)).font(Theme.label(10)).opacity(0.7)
                    }
                }
                .buttonStyle(GameButtonStyle(kind: .secondary))
            }
        }
        .frame(minWidth: 210, alignment: .trailing)
        .panel(padding: 12)
    }
}

// MARK: - Key hints

private struct HintsRow: View {
    let hud: DigHUD
    let controller: Bool

    var body: some View {
        HStack(spacing: 14) {
            KeyHint(DigKeys.glyph(.up, controller: controller), "Move")
            KeyHint(controller ? "A" : "Space / Click", "Dig (hold)")
            KeyHint(controller ? "LB RB" : "Q R", "Tool")
            if hud.target.artifact?.canLift == true {
                KeyHint(DigKeys.glyph(.secondary, controller: controller), "Lift")
            } else if hud.canOpenTrench {
                KeyHint(DigKeys.glyph(.secondary, controller: controller), "New trench")
            }
            KeyHint(DigKeys.glyph(.tertiary, controller: controller), "Tent")
            KeyHint(controller ? "RS" : "Right-drag", "Camera")
            KeyHint(controller ? "RS click" : "Scroll", "Zoom")
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
        .background(Capsule().fill(Theme.papyrus.opacity(0.92)))
        .allowsHitTesting(false)
    }
}

// MARK: - Tool belt

private struct ToolBelt: View {
    let director: DigDirector
    let tools: [DigToolChip]
    let controller: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(controller ? "LB" : "Q").font(Theme.label(11)).foregroundStyle(Theme.papyrus.opacity(0.7))
            ForEach(tools) { t in
                Button { director.selectTool(t.id) } label: { ToolChipView(tool: t, controller: controller) }
                    .buttonStyle(.plain)
            }
            Text(controller ? "RB" : "R").font(Theme.label(11)).foregroundStyle(Theme.papyrus.opacity(0.7))
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.night.opacity(0.72)))
    }
}

private struct ToolChipView: View {
    let tool: DigToolChip
    let controller: Bool

    private var icon: String {
        switch tool.id {
        case "hands": return "hand.raised.fill"
        case "brush": return "paintbrush.fill"
        case "trowel": return "arrowtriangle.down.fill"
        case "scoop": return "tray.fill"
        case "handpick", "pickaxe": return "hammer.fill"
        case "finekit": return "eyedropper"
        case "turiya": return "square.bottomhalf.filled"
        case "crowbar": return "line.diagonal"
        default: return "wrench.and.screwdriver.fill"
        }
    }
    private var verdictColor: Color {
        switch tool.verdictLevel {
        case 3: return Theme.good
        case 2: return Theme.turquoise
        case 1: return Theme.gold
        case 0: return Theme.carnelian
        default: return Theme.inkSoft
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 13, weight: .bold))
                Text(tool.name).font(Theme.label(12)).lineLimit(1)
                Spacer(minLength: 2)
                if !controller && tool.hotkey <= 9 {
                    Text("\(tool.hotkey)").font(Theme.label(9)).foregroundStyle(Theme.inkSoft)
                }
            }
            if tool.wearsOut {
                MeterBar(value: tool.durability, color: tool.durability > 0.3 ? Theme.turquoise : Theme.carnelian, height: 5)
            } else {
                Text("Never wears out").font(Theme.label(9)).foregroundStyle(Theme.inkSoft)
            }
            HStack(spacing: 4) {
                Text(tool.verdict.isEmpty ? " " : tool.verdict).font(Theme.label(11)).foregroundStyle(verdictColor).lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: tool.gentle ? "leaf.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(tool.gentle ? Theme.good : Theme.carnelian)
                    .help(tool.gentle ? "Gentle: safe to use on finds" : "Rough: damages finds it strikes")
            }
        }
        .frame(minWidth: 84, idealWidth: 132, maxWidth: 132)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(tool.broken ? Color.gray.opacity(0.45) : (tool.selected ? Theme.sand : Theme.papyrus))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(tool.selected ? Theme.gold : Theme.ink.opacity(0.3), lineWidth: tool.selected ? 3 : 1)
        )
        .foregroundStyle(Theme.ink.opacity(tool.broken ? 0.55 : 1))
        .scaleEffect(tool.selected ? 1.04 : 1)
        .animation(.easeOut(duration: 0.12), value: tool.selected)
    }
}
