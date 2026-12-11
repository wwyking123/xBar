// xBar local edition, modified 2026-12-11. Licensed under GNU GPLv3.
import SwiftUI

/// The list and the three native drag targets share the same move transaction.
@MainActor
private final class SectionEditors {
    var bars: [MenuBarSection.Name: LayoutBarScrollView] = [:]
}

private struct SectionStrip: NSViewRepresentable {
    let appState: AppState
    let section: MenuBarSection.Name
    let editors: SectionEditors

    func makeNSView(context: Context) -> LayoutBarScrollView {
        let view = LayoutBarScrollView(appState: appState, section: section)
        editors.bars[section] = view
        return view
    }

    func updateNSView(_ view: LayoutBarScrollView, context: Context) {}
}

struct XBarLayout: View {
    let appState: AppState
    @State private var editors = SectionEditors()
    @State private var busy = false
    @State private var message: String?
    @State private var refreshing = false

    private var sections: [MenuBarSection.Name] { [.visible, .hidden, .alwaysHidden] }
    private var cache: MenuBarItemManager.ItemCache { appState.itemManager.itemCache }

    var body: some View {
        XBarCard(title: "图标布局") {
            if cache.managedItems.isEmpty {
                Text(appState.itemManager.areControlItemsMissing
                         ? "请在系统设置的「菜单栏」中允许 xBar 显示，然后刷新图标。"
                         : "尚未读取到菜单栏图标。请检查辅助功能权限，然后刷新。")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 8) {
                    Text("始终隐藏").frame(width: 56)
                    Text("隐藏").frame(width: 42)
                    Text("图标").frame(maxWidth: .infinity, alignment: .leading)
                    Text("快捷键").frame(width: 134)
                }.font(.caption.bold()).foregroundStyle(.secondary)
                VStack(spacing: 4) {
                    ForEach(sections, id: \.self) { section in
                        ForEach(cache.managedItems(for: section).filter { !$0.isControlItem }, id: \.windowID) { item in
                            itemRow(item, section: section)
                        }
                    }
                }
            }
            HStack {
                if busy { ProgressView().controlSize(.small) }
                if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button("刷新图标", systemImage: "arrow.clockwise") { Task { await refresh() } }
                    .disabled(busy || refreshing)
            }
        }
        XBarCard(title: "拖动排序") {
            ForEach(sections, id: \.self) { section in
                HStack(spacing: 8) {
                    Text(section == .visible ? "显示" : section == .hidden ? "隐藏" : "始终隐藏")
                        .font(.callout).frame(width: 58, alignment: .leading)
                    SectionStrip(appState: appState, section: section, editors: editors)
                        .frame(height: 36).frame(maxWidth: .infinity)
                        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
                }
            }
            Text("拖动图标可调整顺序或换组。按住 ⌥ 点击 xBar 图标可查看始终隐藏的项目。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .task {
            appState.imageCache.markSettingsPaneOpened()
            await refresh()
        }
        .onDisappear { appState.imageCache.markSettingsPaneClosed() }
    }

    @ViewBuilder
    private func itemRow(_ item: MenuBarItem, section: MenuBarSection.Name) -> some View {
        HStack(spacing: 8) {
            checkbox("始终隐藏", item: item, section: section, choice: .alwaysHidden)
                .frame(width: 56)
            checkbox("隐藏", item: item, section: section, choice: .hidden)
                .frame(width: 42)
            HStack(spacing: 8) {
                if let preview = appState.imageCache.images[item.tag]?.nsImage {
                    Image(nsImage: preview).resizable().scaledToFit()
                        .frame(maxWidth: 70, maxHeight: 20)
                } else if let icon = item.sourceApplication?.icon {
                    Image(nsImage: icon).resizable().frame(width: 19, height: 19)
                }
                Text(item.displayName).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
            }.padding(.horizontal, 8).frame(height: 28)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
            if let hotkey = appState.menuBarManager.itemHotkeys[item.uniqueIdentifier] {
                HotkeyRecorder(hotkey: hotkey) { EmptyView() }.frame(width: 134)
            } else {
                Text("—").foregroundStyle(.tertiary).frame(width: 134)
            }
        }.help(item.displayName)
    }

    private func checkbox(_ label: String, item: MenuBarItem, section: MenuBarSection.Name, choice: MenuBarSection.Name) -> some View {
        Toggle(label, isOn: Binding(get: { section == choice }, set: { checked in
            let target: MenuBarSection.Name = checked ? choice : .visible
            guard !busy, let bar = editors.bars[target] else { return }
            busy = true
            message = nil
            Task {
                let arrived = await bar.paddingView.placeFromList(item)
                if !arrived { message = "未能移动「\(item.displayName)」。可以刷新后重试，或在下方拖动图标。" }
                busy = false
            }
        }))
        .labelsHidden().toggleStyle(.checkbox)
        .accessibilityLabel("\(item.displayName) · \(label)")
        .disabled(busy || !item.isMovable || !item.canBeHidden)
    }

    private func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        await appState.itemManager.cacheItemsRegardless(options: .init(skipRecentMoveCheck: true))
        if appState.permissions.screenRecording.hasPermission {
            await appState.imageCache.updateCacheWithoutChecks(sections: sections)
        }
    }
}
