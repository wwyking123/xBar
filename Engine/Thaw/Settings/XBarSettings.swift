// xBar local edition, modified 2026-12-11. Licensed under GNU GPLv3.
import LaunchAtLogin
import SwiftUI

struct XBarSettings: View {
    let appState: AppState
    @State private var showingPermissions = false

    private var layoutSelected: Bool {
        appState.navigationState.settingsNavigationIdentifier == .menuBarLayout
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 70, height: 70)
                    .frame(maxWidth: .infinity)
                Text("xBar").font(.title2.bold()).frame(maxWidth: .infinity)
                    .padding(.bottom, 29)
                navigation("菜单栏", symbol: "menubar.rectangle", selected: !layoutSelected) {
                    appState.navigationState.settingsNavigationIdentifier = .general
                }
                navigation("菜单栏布局", symbol: "rectangle.3.group", selected: layoutSelected) {
                    appState.navigationState.settingsNavigationIdentifier = .menuBarLayout
                }
                Spacer()
                Button { showingPermissions = true } label: {
                    Label("使用权限", systemImage: "hand.raised")
                }
                .buttonStyle(.plain).foregroundStyle(.secondary).padding(10)
            }
            .padding(.horizontal, 12).padding(.top, 28).padding(.bottom, 12)
            .frame(width: 174).background(.regularMaterial)

            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(layoutSelected ? "菜单栏布局" : "菜单栏")
                        .font(.system(size: 27, weight: .bold))
                    if layoutSelected {
                        XBarLayout(appState: appState)
                    } else {
                        XBarGeneral(appState: appState)
                    }
                }
                .frame(maxWidth: 790, alignment: .leading)
                .padding(28).frame(maxWidth: .infinity)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .sheet(isPresented: $showingPermissions) {
            XBarPermissions(appState: appState, firstLaunch: false) { showingPermissions = false }
        }
    }

    private func navigation(_ title: String, symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 14, weight: .medium))
                .padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 35).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? Color.white : Color.primary)
        .background(selected ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct XBarCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(title).font(.headline)
            content
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).stroke(.quaternary, lineWidth: 1) }
    }
}

private struct XBarGeneral: View {
    let appState: AppState

    private var displays: DisplaySettingsManager { appState.settings.displaySettings }
    private var floating: Bool { displays.configurationForActiveDisplay().useIceBar }

    private func setMode(_ enabled: Bool) {
        appState.menuBarManager.iceBarPanel.close()
        displays.globalConfiguration = displays.globalConfiguration.withUseIceBar(enabled)
        displays.configurations = displays.configurations.mapValues { $0.withUseIceBar(enabled) }
        appState.settings.general.useIceBar = enabled
        if !enabled {
            appState.settings.general.showOnHover = true
            appState.settings.general.showOnClick = false
            appState.settings.advanced.showOnHoverDelay = 0.2
        } else {
            setTrigger(UserDefaults.standard.integer(forKey: "FoldBarFloatingTrigger"))
        }
    }

    private func setTrigger(_ trigger: Int) {
        UserDefaults.standard.set(trigger, forKey: "FoldBarFloatingTrigger")
        appState.settings.general.showOnClick = trigger == 1
        appState.settings.general.showOnHover = trigger == 2
        appState.settings.advanced.showOnHoverDelay = 0.5
    }

    var body: some View {
        @Bindable var general = appState.settings.general
        XBarCard(title: "通用设置") {
            LaunchAtLogin.Toggle { Text("登录时启动 xBar") }
            Divider()
            Picker("显示模式", selection: Binding(get: { floating }, set: setMode)) {
                Text("聚合模式").tag(true)
                Text("普通模式").tag(false)
            }
            .pickerStyle(.segmented)
            Text(floating ? "点击菜单栏中的 xBar 图标，在浮动栏里打开隐藏项目。" : "将指针停在菜单栏空白处 0.2 秒，直接在原菜单栏展开图标。")
                .font(.callout).foregroundStyle(.secondary)
        }
        XBarCard(title: "展开与收起") {
            if floating {
                Picker("展开方式", selection: Binding(get: {
                    general.showOnHover ? 2 : (general.showOnClick ? 1 : 0)
                }, set: setTrigger)) {
                    Text("点击 xBar 图标").tag(0)
                    Text("也可点击菜单栏空白处").tag(1)
                    Text("也可在空白处悬停 0.5 秒").tag(2)
                }
                .pickerStyle(.radioGroup)
                Divider()
            }
            Toggle("自动收起", isOn: $general.autoRehide)
            HStack {
                Text("收起延迟")
                Slider(value: $general.rehideInterval, in: 1...60, step: 1)
                    .accessibilityLabel("收起延迟")
                Text("\(Int(general.rehideInterval)) 秒").monospacedDigit().frame(width: 42, alignment: .trailing)
            }
            .disabled(!general.autoRehide)
        }
        XBarCard(title: "外观") {
            Picker("菜单栏图标", selection: $general.iceIcon) {
                ForEach(ControlItemImageSet.userSelectableIceIcons) { icon in
                    HStack {
                        if let image = icon.hidden.nsImage(for: appState) { Image(nsImage: image) }
                        Text(icon.name.localized)
                    }.tag(icon)
                }
            }
            HStack {
                Text("菜单栏图标间距")
                Spacer()
                Stepper(value: Binding(get: { displays.activeDisplaySpacingOffset }, set: { value in
                    displays.spacingApplyMode = .writeOnly
                    displays.performUserSpacingChange {
                        displays.globalConfiguration = displays.globalConfiguration.withItemSpacingOffset(Double(value))
                        displays.configurations = displays.configurations.mapValues { $0.withItemSpacingOffset(Double(value)) }
                    }
                }), in: -16...16) {
                    let offset = displays.activeDisplaySpacingOffset
                    Text(offset == 0 ? "系统默认" : String(format: "%+d pt", offset)).monospacedDigit()
                }.fixedSize()
            }
            Text("间距会在各应用下次启动时生效。").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct XBarPermissions: View {
    let appState: AppState
    let firstLaunch: Bool
    let finish: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60)
                Text("xBar 使用权限").font(.title.bold())
            }
            XBarCard(title: "辅助功能") {
                permission(appState.permissions.accessibility, explanation: "移动真实菜单栏图标，并在你点击时打开对应的菜单。")
            }
            XBarCard(title: "屏幕与系统音频录制（可选）") {
                permission(appState.permissions.screenRecording, explanation: "读取菜单栏图标预览，让温度、网速等项目在浮动栏中显示实际内容。")
            }
            HStack {
                if firstLaunch { Button("退出 xBar") { NSApp.terminate(nil) } }
                Spacer()
                Button(firstLaunch ? "进入设置" : "完成", action: finish)
                    .buttonStyle(.borderedProminent)
                    .disabled(firstLaunch && !appState.permissions.accessibility.hasPermission)
            }
        }.padding(26).frame(width: 480)
    }

    private func permission(_ permission: Permission, explanation: String) -> some View {
        HStack(spacing: 16) {
            Text(explanation).font(.callout).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if permission.hasPermission {
                Label("已允许", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("去授权") { permission.performRequest() }
            }
        }
    }
}
