// xBar local edition, modified 2026-12-11. Licensed under GNU GPLv3.
//
//  PermissionsWindow.swift
//  Project: Thaw
//
//  Copyright (Ice) © 2023–2025 Jordan Baird
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import SwiftUI

/// Hosts the first-launch onboarding tour, or the standalone permissions view
/// on later launches.
struct PermissionsWindow: Scene {
    let appState: AppState

    var body: some Scene {
        IceWindow(id: .permissions) {
            permissionsContent
                .onWindowChange { window in
                    guard let window else {
                        return
                    }
                    window.standardWindowButton(.closeButton)?.isHidden = true
                    window.standardWindowButton(.miniaturizeButton)?.isHidden = true
                    window.standardWindowButton(.zoomButton)?.isHidden = true
                    if let contentView = window.contentView {
                        withMutableCopy(of: contentView.safeAreaInsets) { insets in
                            insets.bottom = -insets.bottom
                            insets.left = -insets.left
                            insets.right = -insets.right
                            insets.top = -insets.top
                            contentView.additionalSafeAreaInsets = insets
                        }
                    }
                }
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .environment(appState)
    }

    private var permissionsContent: some View {
        XBarPermissions(appState: appState, firstLaunch: true) {
            appState.completeFirstLaunchSetup()
        }
    }
}
