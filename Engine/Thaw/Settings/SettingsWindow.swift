// xBar local edition, modified 2026-12-11. Licensed under GNU GPLv3.
//
//  SettingsWindow.swift
//  Project: Thaw
//
//  Copyright (Ice) © 2023–2025 Jordan Baird
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import SwiftUI

// MARK: - SettingsWindow

struct SettingsWindow: Scene {
    @Bindable var appState: AppState

    var body: some Scene {
        IceWindow(id: .settings) {
            XBarSettings(appState: appState)
                .frame(minWidth: 800, minHeight: 560)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 880, height: 660)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .environment(appState)
    }
}
