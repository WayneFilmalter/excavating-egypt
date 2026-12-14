import SwiftUI
import GameCore

/// Field journal: the current site's notes first, then the entries unlocked so far.
struct JournalTab: View {
    @State private var app = AppModel.shared
    @State private var focus = MenuFocus()
    /// nil shows the current site's page; otherwise the id of the open entry.
    @State private var openID: String?

    private var entries: [JournalEntry] { app.game.availableJournal }

    var body: some View {
        let list = entries
        VStack(spacing: 10) {
            HStack {
                Text("Field Journal").font(Theme.title(24))
                Spacer()
                let unread = list.filter { !app.game.state.readJournalIDs.contains($0.id) }.count
                if unread > 0 {
                    Text("\(unread) unread").font(Theme.label(12)).foregroundStyle(Theme.carnelian)
                }
            }
            HStack(alignment: .top, spacing: 14) {
                index(list).frame(width: 300)
                reader(list)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFBF4E2)))
            }
            TentHintBar([(.move, "Choose"), (.confirm, "Read"), (.tabs, "Tabs"), (.back, "Back to dig")])
        }
        .panel(padding: 18)
        .onAppear { focus.count = list.count + 1 }
        .onChange(of: list.count) { _, n in focus.count = n + 1 }
        .tentLayer("tent.journal", depth: 1) { action in
            let current = entries
            focus.count = current.count + 1
            switch action {
            case .up: focus.move(-1); return true
            case .down: focus.move(1); return true
            case .confirm, .right: open(focus.index, current); return true
            default: return false
            }
        }
    }

    private func open(_ row: Int, _ list: [JournalEntry]) {
        if row == 0 {
            openID = nil
        } else if let e = list[tentSafe: row - 1] {
            openID = e.id
            app.game.markJournalRead(e.id)
        }
        AudioDirector.shared.play(.uiSelect)
    }

    private func index(_ list: [JournalEntry]) -> some View {
        let read = app.game.state.readJournalIDs
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    indexRow(icon: "mappin.and.ellipse", title: app.game.currentSite.name, sub: "This site",
                             unread: false, open: openID == nil, focused: focus.index == 0)
                        .id(0)
                        .onTapGesture { focus.index = 0; open(0, list) }
                    if list.isEmpty {
                        Text("More entries appear as you travel to new sites.")
                            .font(Theme.body(12)).foregroundStyle(Theme.inkSoft).padding(8)
                    }
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, e in
                        indexRow(icon: e.topic.tentIcon, title: e.title, sub: e.topic.tentTitle,
                                 unread: !read.contains(e.id), open: openID == e.id, focused: focus.index == i + 1)
                            .id(i + 1)
                            .onTapGesture { focus.index = i + 1; open(i + 1, list) }
                    }
                }
                .padding(4)
            }
            .onChange(of: focus.index) { _, i in
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(i, anchor: .center) }
            }
        }
    }

    private func indexRow(icon: String, title: String, sub: String, unread: Bool, open: Bool, focused: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).frame(width: 22).foregroundStyle(Theme.lapis)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(unread ? Theme.title(14) : Theme.body(14)).lineLimit(2)
                Text(sub).font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            if unread { Circle().fill(Theme.carnelian).frame(width: 8, height: 8) }
        }
        .padding(9)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 10).fill(open ? Theme.gold.opacity(0.3) : Theme.sand.opacity(0.45)))
        .focusRing(focused, radius: 10)
    }

    @ViewBuilder
    private func reader(_ list: [JournalEntry]) -> some View {
        ScrollView {
            if let id = openID, let e = list.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: 12) {
                    Label(e.topic.tentTitle, systemImage: e.topic.tentIcon).font(Theme.label(12)).foregroundStyle(Theme.lapis)
                    Text(e.title).font(Theme.title(26))
                    Text(e.body).font(.system(size: 17, design: .serif)).lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(24)
                .frame(maxWidth: 760, alignment: .leading)
            } else {
                sitePage
            }
        }
    }

    private var sitePage: some View {
        let site = app.game.currentSite
        return VStack(alignment: .leading, spacing: 12) {
            Text(site.name).font(Theme.title(28))
            if let ancient = site.ancientName, !ancient.isEmpty {
                Text(ancient).font(.system(size: 16, design: .serif)).italic().foregroundStyle(Theme.inkSoft)
            }
            Text([site.modernLocation, site.era].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            if !site.intro.isEmpty {
                Text(site.intro).font(Theme.body(16)).fixedSize(horizontal: false, vertical: true)
            }
            if !site.journal.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    TentSectionTitle(text: "From the field journal")
                    Text(site.journal).font(.system(size: 17, design: .serif)).italic().lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sand.opacity(0.45)))
            }
            if !site.facts.isEmpty {
                TentSectionTitle(text: "Facts")
                ForEach(Array(site.facts.enumerated()), id: \.offset) { _, f in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "seal.fill").font(.system(size: 8)).foregroundStyle(Theme.gold)
                        Text(f).font(Theme.body(15)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: 760, alignment: .leading)
    }
}
