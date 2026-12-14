import SwiftUI
import GameCore

/// The museum label for one exhibit, styled like a printed gallery card.
struct MuseumLabelCard: View {
    let instance: ArtifactInstance
    @Bindable var model: MuseumModel
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared

    var body: some View {
        let g = app.game
        let spec = Content.artifact(instance.specID)
        let value = g.value(of: instance)
        let perSecond = value * Balance.museumRate * g.museumMultiplier
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    if spec?.isHeadline == true {
                        Label("Headline find", systemImage: "star.fill").font(Theme.label(11)).foregroundStyle(Theme.gold)
                    }
                    Text(spec?.name ?? "Unknown find").font(Theme.title(22)).fixedSize(horizontal: false, vertical: true)
                    if let site = spec.flatMap({ Content.site($0.siteID) }) {
                        Text("Excavated at \(site.name)").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                    }
                }
                Spacer()
                Button { model.labelOpen = false; AudioDirector.shared.play(.uiBack) } label: { Image(systemName: "xmark") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
            }
            .padding(.bottom, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        facts(spec).id(0)
                        if let spec {
                            section("About", spec.summary).id(1)
                            section("Discovery", spec.discovery).id(2)
                            factList(spec).id(3)
                        }
                        status(value: value, perSecond: perSecond).id(4)
                    }
                    .padding(.trailing, 6)
                }
                .onChange(of: model.labelRow) { _, r in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(r, anchor: .top) }
                }
            }

            Divider().padding(.vertical, 8)
            HStack {
                Button { model.moveToStoreroom(instance.id) } label: {
                    Label("Move to storeroom", systemImage: "shippingbox")
                }
                .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                KeyHint(input.usingController ? "X" : "E", "")
                Spacer()
                KeyHint(input.usingController ? "B" : "Esc", "Close")
            }
        }
        .panel(padding: 16)
    }

    private func facts(_ spec: ArtifactSpec?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let spec {
                row("Material", spec.material)
                row("Period", spec.period)
                row("Dynasty", spec.dynasty)
                row("Date", spec.dateText)
                row("The real object is in", spec.currentLocation)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrusDark.opacity(0.5)))
    }

    @ViewBuilder
    private func row(_ k: String, _ v: String) -> some View {
        if !v.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(k).font(Theme.label(11)).foregroundStyle(Theme.inkSoft).frame(width: 118, alignment: .leading)
                Text(v).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ text: String) -> some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased()).font(Theme.label(11)).foregroundStyle(Theme.lapis)
                Text(text).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func factList(_ spec: ArtifactSpec) -> some View {
        if !spec.facts.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text("DID YOU KNOW?").font(Theme.label(11)).foregroundStyle(Theme.lapis)
                ForEach(Array(spec.facts.enumerated()), id: \.offset) { _, f in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("𓋹").font(Theme.glyph(12)).foregroundStyle(Theme.gold)
                        Text(f).font(Theme.body(12)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func status(value: Double, perSecond: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("IN YOUR COLLECTION").font(Theme.label(11)).foregroundStyle(Theme.lapis)
            HStack {
                Text("Condition").font(Theme.label(12))
                MeterBar(value: instance.condition, color: instance.condition > 0.7 ? Theme.good : Theme.gold, height: 7)
                Text("\(Int(instance.condition * 100))%").font(Theme.number(12))
            }
            HStack(spacing: 6) {
                ForEach(WorkbenchAction.allCases, id: \.self) { a in
                    let q = instance.quality(a)
                    HStack(spacing: 3) {
                        Image(systemName: q != nil ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(q != nil ? Theme.good : Theme.inkSoft.opacity(0.6))
                        Text(a.title).font(Theme.label(11))
                        if let q { Text("\(Int(q * 100))%").font(Theme.number(10)).foregroundStyle(Theme.inkSoft) }
                    }
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.papyrusDark.opacity(0.6)))
                }
            }
            if !instance.isFullyProcessed {
                Text("Unfinished workbench tasks are done in the tent and raise its value.")
                    .font(Theme.body(11)).foregroundStyle(Theme.inkSoft)
            }
            HStack {
                Text("Value").font(Theme.label(12))
                Spacer()
                Text(Format.cash(value)).font(Theme.number(14))
            }
            HStack {
                Text("Earns").font(Theme.label(12))
                Spacer()
                Text(Format.cash(perSecond) + " / s").font(Theme.number(14)).foregroundStyle(Theme.good)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.gold.opacity(0.7), lineWidth: 1.5))
    }
}
