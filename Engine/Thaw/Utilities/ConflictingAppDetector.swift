// FoldBar local edition, modified 2026-12-11. Licensed under GNU GPLv3.
//
//  ConflictingAppDetector.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import AppKit

/// Detects other running menu bar management apps that may conflict with Thaw.
enum ConflictingAppDetector {
    /// Known menu bar management app bundle identifiers and their display names.
    private static let knownConflictingApps: [String: String] = [
        "com.jordanbaird.Ice": "Ice",
        "com.surteesstudios.Bartender": "Bartender",
        "com.dwarvesv.minimalbar": "Hidden Bar",
        "com.macpaw.CleanMyMac-setapp": "CleanMyMac Menu",
        "cn.better365.iBar": "iBar",
        "com.stonerl.Thaw": "Thaw",
        "com.HyperartFlow.Barbee": "Barbee",
        "com.sanebar.app": "SaneBar",
    ]

    /// Returns the display names of any conflicting menu bar managers currently running.
    @MainActor
    static func detectConflictingApps() -> [String] {
        let runningApps = NSWorkspace.shared.runningApplications
        var conflicts: [String] = []

        for app in runningApps {
            guard let bundleID = app.bundleIdentifier else { continue }
            if let name = knownConflictingApps[bundleID], !app.isTerminated {
                conflicts.append(name)
            }
        }

        return conflicts
    }

    /// Shows a warning alert listing the conflicting apps. Returns `true` if the user chose to continue.
    @MainActor
    @discardableResult
    static func showWarningIfNeeded() -> Bool {
        let conflicts = detectConflictingApps()
        guard !conflicts.isEmpty else { return true }

        let appList = conflicts.joined(separator: ", ")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "另一个菜单栏管理器正在运行"
        alert.informativeText = "建议先退出「\(appList)」，再使用 xBar，以免两个应用同时调整图标位置。"
        alert.addButton(withTitle: "继续打开 xBar")
        alert.addButton(withTitle: "退出 xBar")

        let response = alert.runModal()
        if response == .alertSecondButtonReturn {
            NSApp.terminate(nil)
            return false
        }
        return true
    }
}
