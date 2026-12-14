import SwiftUI
import GameCore

/// Pause / settings menu: a papyrus panel over the dimmed game. Fully usable with a controller,
/// the keyboard or the mouse. While open it swallows every action so nothing reaches the
/// screen underneath; Pause closes it (through the global handler) and Back closes or steps back.
struct PauseMenu: View {
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared
    @State private var model = PauseModel()

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if model.page == .main { model.close() } }

            VStack(spacing: 0) {
                header
                Divider().overlay(Theme.ink.opacity(0.3)).padding(.vertical, 10)
                Group {
                    switch model.page {
                    case .main: mainPage
                    case .controls: ControlsReference(model: model)
                    case .controller: ControllerPage(model: model)
                    case .confirmReset: resetPage
                    case .remap: RemapPage(model: model)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider().overlay(Theme.ink.opacity(0.3)).padding(.vertical, 10)
                footer
            }
            .panel(padding: 22)
            .frame(width: 600)
            .frame(maxHeight: 660)
            .transition(.scale(scale: 0.96).combined(with: .opacity))
        }
        .inputHandler("pause") { action in model.handle(action) }
        .onDisappear { model.cancelCapture() }
        .animation(.easeOut(duration: 0.15), value: model.page)
    }

    // MARK: Header / footer

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(pageTitle).font(Theme.title(28)).foregroundStyle(Theme.lapis)
            Spacer()
            Label(Self.playTime(app.game.state.stats.secondsPlayed), systemImage: "hourglass")
                .font(Theme.label(13))
                .foregroundStyle(Theme.inkSoft)
                .help("Time played")
        }
    }

    private var pageTitle: String {
        switch model.page {
        case .main: return "Paused"
        case .controls: return "Controls"
        case .controller: return "Controller"
        case .confirmReset: return "Reset progress?"
        case .remap: return "Remap controller"
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                let c = input.usingController
                KeyHint(c ? "D-pad" : "Arrows", "Move")
                if model.page == .main { KeyHint(c ? "Left/Right" : "Left/Right", "Adjust") }
                KeyHint(c ? "A" : "Return", "Select")
                KeyHint(c ? "B" : "Esc", model.page == .main ? "Resume" : "Back")
                KeyHint(c ? "Menu" : "P", "Close")
                Spacer()
                if model.savedFlash {
                    Label("Saved", systemImage: "checkmark.circle.fill")
                        .font(Theme.label(12)).foregroundStyle(Theme.good)
                }
            }
            Text("All history in this game is drawn from published sources; see docs/sources in the project.")
                .font(Theme.label(10.5))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Main

    private var mainPage: some View {
        VStack(spacing: 6) {
            ForEach(PauseModel.Item.allCases, id: \.self) { item in
                row(item)
            }
        }
    }

    @ViewBuilder
    private func row(_ item: PauseModel.Item) -> some View {
        let focused = model.item == item
        let s = app.game.state.settings
        HStack(spacing: 12) {
            Image(systemName: icon(item))
                .frame(width: 22)
                .foregroundStyle(item == .reset ? Theme.carnelian : Theme.lapis)
            Text(item.title).font(Theme.body(15))
            Spacer(minLength: 10)
            switch item {
            case .music:
                VolumeControl(value: s.musicVolume, muted: s.muted) { model.setMusic($0) } commit: {
                    AudioDirector.shared.play(.uiSelect)
                }
            case .sound:
                VolumeControl(value: s.sfxVolume, muted: s.muted) { model.setSound($0) } commit: {
                    AudioDirector.shared.play(.uiSelect)
                }
            case .mute:
                ToggleChip(on: s.muted, onText: "Muted", offText: "Sound on") { model.item = item; model.toggleMute() }
            case .rumble:
                ToggleChip(on: s.rumble, onText: "On", offText: "Off") { model.item = item; model.toggleRumble() }
            case .controller:
                Text(input.controllerName ?? "None connected")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft).lineLimit(1)
                Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
            case .controls:
                Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(focused ? Theme.papyrusDark : Color.clear)
        )
        .focusRing(focused, radius: 10)
        .contentShape(Rectangle())
        .onHover { if $0 { model.item = item } }
        .onTapGesture {
            // Sliders and chips handle their own clicks; the row click covers the rest.
            switch item {
            case .music, .sound, .mute, .rumble: model.item = item
            default: model.activate(item)
            }
        }
    }

    private func icon(_ item: PauseModel.Item) -> String {
        switch item {
        case .resume: return "play.fill"
        case .music: return "music.note"
        case .sound: return "speaker.wave.2.fill"
        case .mute: return "speaker.slash.fill"
        case .rumble: return "waveform.path"
        case .controls: return "keyboard"
        case .controller: return "gamecontroller.fill"
        case .save: return "square.and.arrow.down.fill"
        case .reset: return "arrow.counterclockwise"
        case .quit: return "power"
        }
    }

    // MARK: Reset confirm

    private var resetPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("This wipes every find, upgrade, exhibit and coin and starts a new expedition. It cannot be undone.")
                .font(Theme.body())
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Button("Cancel") { model.backToMain(from: .confirmReset) }
                    .buttonStyle(GameButtonStyle(kind: .secondary))
                    .focusRing(model.resetChoice == 0)
                    .onHover { if $0 { model.resetChoice = 0 } }
                Button("Reset everything") { model.confirmReset() }
                    .buttonStyle(GameButtonStyle(kind: .danger))
                    .focusRing(model.resetChoice == 1)
                    .onHover { if $0 { model.resetChoice = 1 } }
            }
        }
    }

    static func playTime(_ seconds: Double) -> String {
        let s = Int(max(0, seconds))
        let h = s / 3600, m = (s % 3600) / 60
        if h > 0 { return "\(h)h \(m)m played" }
        if m > 0 { return "\(m)m played" }
        return "Just started"
    }
}

// MARK: - Small controls

private struct VolumeControl: View {
    let value: Double
    let muted: Bool
    let set: (Double) -> Void
    let commit: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Slider(value: Binding(get: { value }, set: { set($0) }), in: 0...1) { editing in
                if !editing { commit() }
            }
            .tint(Theme.gold)
            .frame(width: 170)
            .opacity(muted ? 0.45 : 1)
            Text("\(Int((value * 100).rounded()))%")
                .font(Theme.number(13))
                .frame(width: 44, alignment: .trailing)
        }
    }
}

private struct ToggleChip: View {
    let on: Bool
    let onText: String
    let offText: String
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            Text(on ? onText : offText)
                .frame(minWidth: 70)
        }
        .buttonStyle(GameButtonStyle(kind: on ? .primary : .secondary, compact: true))
    }
}

// MARK: - Controls reference

private struct ControlsReference: View {
    let model: PauseModel

    private struct Line: Identifiable {
        let id: Int
        let action: String
        let controller: String
        let keyboard: String
    }

    private var lines: [Line] {
        var out = InputAction.allCases.enumerated().map {
            Line(id: $0.offset, action: $0.element.displayName, controller: $0.element.controllerHint, keyboard: $0.element.keyboardHint)
        }
        let n = out.count
        out.append(Line(id: n, action: "Choose a tool", controller: "LB / RB", keyboard: "1 - 9"))
        out.append(Line(id: n + 1, action: "Dig", controller: "Hold A", keyboard: "Hold Space, or click / hold the mouse"))
        out.append(Line(id: n + 2, action: "Orbit camera", controller: "Right stick", keyboard: "Right-drag with the mouse"))
        out.append(Line(id: n + 3, action: "Zoom", controller: "Stick clicks", keyboard: "Scroll wheel, = and -"))
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Action").frame(width: 150, alignment: .leading)
                Text("Controller").frame(width: 190, alignment: .leading)
                Text("Keyboard and mouse")
            }
            .font(Theme.label(12))
            .foregroundStyle(Theme.lapis)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(lines) { line in
                            HStack(alignment: .top) {
                                Text(line.action).font(Theme.label(12.5)).frame(width: 150, alignment: .leading)
                                Text(line.controller).font(Theme.body(12.5)).frame(width: 190, alignment: .leading)
                                Text(line.keyboard).font(Theme.body(12.5))
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 4).padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(line.id == model.controlsRow ? Theme.papyrusDark : (line.id % 2 == 0 ? Theme.ink.opacity(0.04) : .clear))
                            )
                            .id(line.id)
                        }
                    }
                }
                .frame(height: 360)
                .onChange(of: model.controlsRow) { _, row in
                    withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(row, anchor: .center) }
                }
            }
            Text("Generic controllers can be remapped under Controller. Number keys pick a tool directly.")
                .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
        }
    }
}

// MARK: - Controller status and input test

private struct ControllerPage: View {
    let model: PauseModel
    @State private var input = InputRouter.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            status
            test
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.ink.opacity(0.05)))
                .focusRing(model.controllerItem == .test)
                .onHover { if $0 { model.controllerItem = .test } }
            HStack(spacing: 12) {
                if model.controllerItems.contains(.remap) {
                    Button("Remap generic controller") { model.activateController(.remap) }
                        .buttonStyle(GameButtonStyle(kind: .primary))
                        .focusRing(model.controllerItem == .remap)
                        .onHover { if $0 { model.controllerItem = .remap } }
                }
                Button("Back") { model.activateController(.back) }
                    .buttonStyle(GameButtonStyle(kind: .secondary))
                    .focusRing(model.controllerItem == .back)
                    .onHover { if $0 { model.controllerItem = .back } }
                Spacer()
                if let notice = model.notice {
                    Text(notice).font(Theme.label(11)).foregroundStyle(Theme.carnelian)
                }
            }
        }
    }

    @ViewBuilder private var status: some View {
        if input.controllers.isEmpty {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "gamecontroller").font(.system(size: 22)).foregroundStyle(Theme.inkSoft)
                Text("No controller detected: plug one in or pair it in System Settings > Bluetooth")
                    .font(Theme.body(14))
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(input.controllers) { c in
                    HStack(spacing: 10) {
                        Image(systemName: "gamecontroller.fill").foregroundStyle(Theme.turquoise)
                        Text(c.name).font(Theme.body(14)).lineLimit(1)
                        Spacer()
                        Text(c.kind == .standard
                             ? "Standard layout" + (c.supportsRumble ? ", rumble" : "")
                             : "Generic pad, remappable")
                            .font(Theme.label(11))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                if input.controllers.contains(where: { $0.kind == .standard }) {
                    Text("Recognised controllers use the standard layout (see Controls).")
                        .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }

    private var test: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Input test").font(Theme.label(13)).foregroundStyle(Theme.lapis)
                Spacer()
                Text(input.lastControlName.map { "Last pressed: \($0)" } ?? "Press any button")
                    .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
            HStack(alignment: .center, spacing: 14) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4), spacing: 5) {
                    ForEach(InputAction.allCases, id: \.self) { a in
                        let lit = input.heldActions.contains(a)
                        Text(a.displayName)
                            .font(Theme.label(10.5))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(lit ? Theme.turquoise : Theme.ink.opacity(0.08)))
                            .foregroundStyle(lit ? Color.white : Theme.ink.opacity(0.7))
                            .animation(.easeOut(duration: 0.08), value: lit)
                    }
                }
                TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { _ in
                    HStack(spacing: 10) {
                        StickDot(label: "L", value: input.leftStick)
                        StickDot(label: "R", value: input.rightStick)
                    }
                }
            }
        }
    }
}

private struct StickDot: View {
    let label: String
    let value: SIMD2<Float>

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Circle().fill(Theme.ink.opacity(0.08))
                Circle().strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1.5)
                Circle()
                    .fill(value == .zero ? Theme.inkSoft.opacity(0.5) : Theme.turquoise)
                    .frame(width: 12, height: 12)
                    .offset(x: CGFloat(value.x) * 22, y: CGFloat(-value.y) * 22)
            }
            .frame(width: 56, height: 56)
            Text(label + " stick").font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
        }
    }
}

// MARK: - Remap

private struct RemapPage: View {
    let model: PauseModel
    @State private var input = InputRouter.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let target = model.remapTarget {
                Text(target.name).font(Theme.body(15)).foregroundStyle(Theme.lapis)
                switch model.remapPhase {
                case .intro: intro
                case .capturing: capturing
                case .done: done
                }
            } else {
                Text("No generic controller is connected. Controllers macOS recognises (Xbox, PlayStation, Switch Pro, MFi) always use the standard layout.")
                    .font(Theme.body(14))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Back") { model.backToController() }
                    .buttonStyle(GameButtonStyle(kind: .secondary))
                    .focusRing(true)
            }
            if let msg = model.remapMessage {
                Text(msg).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("You will be asked to press the control for each action in turn. Use the keyboard to Skip (Space) an action you want to keep, or to Cancel (Esc).")
                .font(Theme.body(13.5))
                .fixedSize(horizontal: false, vertical: true)
            mappingTable
            HStack(spacing: 12) {
                button("Start", kind: .primary, index: 0) { model.startCapture() }
                button("Restore default", kind: .secondary, index: 1) { model.resetRemapToDefault() }
                button("Back", kind: .secondary, index: 2) { model.backToController() }
            }
        }
    }

    private func button(_ title: String, kind: GameButtonStyle.Kind, index: Int, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(GameButtonStyle(kind: kind))
            .focusRing(model.remapIntroChoice == index)
            .onHover { if $0 { model.remapIntroChoice = index } }
    }

    private var mappingTable: some View {
        let columns = [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 3) {
            ForEach(PauseModel.remapOrder, id: \.self) { a in
                HStack(spacing: 6) {
                    Text(a.displayName).font(Theme.label(11)).frame(width: 105, alignment: .leading)
                    Text(model.remapWorking.controls(for: a).map(ControllerMapping.displayName).joined(separator: ", ").ifEmpty("not set"))
                        .font(Theme.body(11)).foregroundStyle(Theme.inkSoft).lineLimit(1)
                }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ink.opacity(0.05)))
    }

    private var capturing: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let action = model.currentRemapAction {
                Text("Step \(model.remapStep + 1) of \(PauseModel.remapOrder.count)")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                HStack(spacing: 10) {
                    Image(systemName: "hand.point.up.left.fill").foregroundStyle(Theme.gold)
                    Text("Press the control for ").font(Theme.body(17))
                    + Text(action.displayName).font(Theme.title(19)).foregroundColor(Theme.lapis)
                }
                Text("Usually: \(action.controllerHint)")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                MeterBar(value: Double(model.remapStep) / Double(PauseModel.remapOrder.count), color: Theme.gold)
                HStack(spacing: 12) {
                    Button("Skip (Space)") { model.skipRemapStep() }
                        .buttonStyle(GameButtonStyle(kind: .secondary))
                    Button("Cancel (Esc)") { model.cancelRemap() }
                    .buttonStyle(GameButtonStyle(kind: .secondary))
                }
            }
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 12) {
            mappingTable
            Button("Done") { model.backToController() }
                .buttonStyle(GameButtonStyle(kind: .primary))
                .focusRing(true)
        }
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
