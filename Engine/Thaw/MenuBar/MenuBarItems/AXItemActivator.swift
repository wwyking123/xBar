//
//  AXItemActivator.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import AXSwift6
import Cocoa

/// Activates a menu bar item with AXPress instead of synthetic mouse events,
/// which leak into system gesture handling and trip items like the Wi-Fi
/// picker.
///
/// Controlled by AdvancedSettings.useAXClickDelivery (hidden, default on).
/// On failure the caller falls back to the synthetic click.
@MainActor
enum AXItemActivator {
    enum ActivationError: Error {
        case elementNotFound
        /// The AX frame doesn't line up with the window bounds, so it may be
        /// the wrong item.
        case frameMismatch
        case actionFailed
    }

    /// Matches pressItemViaAccessibility's tolerance.
    private static let frameMatchTolerance: CGFloat = 10

    /// So a non-responsive app can't block a click.
    private static let messagingTimeout: Float = 0.25

    /// A hidden item's screen coordinates may be outside every display. Resolve
    /// its own status button through the source application's extras menu bar.
    static func openFromFloatingBar(
        item: MenuBarItem, button: CGMouseButton, isElectron: Bool,
        anchor: CGPoint, displayID: CGDirectDisplayID
    ) async -> Bool {
        guard let target = sourceButton(for: item), let runningApp = item.sourceApplication ?? item.owningApplication
        else { return false }
        guard let actions = try? target.actions() else { return false }
        let hasMenu = actions.contains(.showMenu) || AXHelpers.children(for: target).contains { AXHelpers.role(for: $0) == .menu }
        let action: Action
        if button == .right && actions.contains(.showMenu) {
            action = .showMenu
        } else if button == .left && (hasMenu || isElectron) && actions.contains(.press) {
            action = .press
        } else {
            // Mouse-only views need an actual mouse-down/up. A generic
            // AXPress can report success while bypassing their mouse handler.
            return false
        }

        let before = ClickReactionVerifier.snapshot(for: item)
        let formerFrontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
        do {
            try target.performAction(action)
        } catch let error as AXError where error != .cannotComplete {
            return false
        } catch {
            // A native menu can enter its tracking loop before replying to AX.
        }
        let screen = CGDisplayBounds(displayID)
        let deadline = ContinuousClock.now + .milliseconds(400)
        repeat {
            let ids = Bridging.getWindowList(option: .onScreen).filter { !before.onScreenWindowIDs.contains($0) }
            let windows = WindowInfo.createWindows(from: ids)
            if let popup = MenuBarItemManager.interfaceWindowToTrack(among: windows, interfacePIDs: before.pids) {
                if positionMenu(of: target, window: popup, anchor: anchor, screen: screen) { return true }
                if screen.intersects(popup.bounds) { return true }
            }
            if formerFrontmost != runningApp.processIdentifier,
               NSWorkspace.shared.frontmostApplication?.processIdentifier == runningApp.processIdentifier {
                return true
            }
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return true }
        } while ContinuousClock.now < deadline
        return false
    }

    static func positionMenu(of item: MenuBarItem, window: WindowInfo, anchor: CGPoint, displayID: CGDirectDisplayID) {
        guard let target = sourceButton(for: item) else { return }
        _ = positionMenu(of: target, window: window, anchor: anchor, screen: CGDisplayBounds(displayID))
    }

    private static func positionMenu(of target: UIElement, window: WindowInfo, anchor: CGPoint, screen: CGRect) -> Bool {
        guard let menu = AXHelpers.children(for: target).first(where: { AXHelpers.role(for: $0) == .menu }),
              let frame = AXHelpers.frame(for: menu), frame.intersects(window.bounds),
              (try? menu.attributeIsSettable(.position)) == true else { return false }
        let origin = CGPoint(
            x: max(screen.minX, min(anchor.x, screen.maxX - frame.width)),
            y: max(screen.minY, min(anchor.y, screen.maxY - frame.height))
        )
        return (try? menu.setAttribute(.position, value: origin)) != nil
    }

    private static func sourceButton(for item: MenuBarItem) -> UIElement? {
        guard let runningApp = item.sourceApplication ?? item.owningApplication,
              let app = AXHelpers.application(for: runningApp)
        else { return nil }
        try? app.setMessagingTimeout(messagingTimeout)
        guard let extras = AXHelpers.extrasMenuBar(for: app) else { return nil }
        let buttons = AXHelpers.children(for: extras)
        let isSharedHost = runningApp.bundleIdentifier == "com.apple.controlcenter"
            || runningApp.bundleIdentifier == "com.apple.systemuiserver"
        let frames = buttons.map { AXHelpers.frame(for: $0) ?? .null }
        guard let index = sourceButtonIndex(frames: frames, target: item.liveBounds, sharedHost: isSharedHost)
        else { return nil }
        let target = buttons[index]
        guard let role = AXHelpers.role(for: target), [.menuBarItem, .menuButton, .button].contains(role) else { return nil }
        try? target.setMessagingTimeout(messagingTimeout)
        return target
    }

    /// The window server may report the host bar as the top window. In that
    /// case accept a native mouse click only over the selected AX status item.
    static func hitTestMatches(_ item: MenuBarItem, at point: CGPoint) -> Bool {
        guard let hit = AXHelpers.element(at: point), let pid = AXHelpers.pid(for: hit),
              pid == item.ownerPID || pid == item.sourcePID,
              let role = AXHelpers.role(for: hit), [.menuBarItem, .menuButton, .button].contains(role),
              let frame = AXHelpers.frame(for: hit),
              frame.center.distance(to: item.liveBounds.center) <= 2 else { return false }
        return true
    }

    static nonisolated func sourceButtonIndex(frames: [CGRect], target: CGRect, sharedHost: Bool) -> Int? {
        if frames.count == 1 && !sharedHost { return 0 }
        let matches = frames.indices.filter { !frames[$0].isEmpty && frames[$0].contains(target.center) }
        return matches.count == 1 ? matches[0] : nil
    }

    /// - Throws: ActivationError when the element can't be resolved and
    ///   verified, or AXPress had no effect. Fall back to a synthetic click;
    ///   after `actionFailed` the item was left alone, so that's safe.
    static func activate(item: MenuBarItem) async throws {
        guard let element = resolveElement(for: item) else {
            throw ActivationError.elementNotFound
        }

        try? element.setMessagingTimeout(messagingTimeout)

        guard let elementFrame = AXHelpers.frame(for: element) else {
            throw ActivationError.frameMismatch
        }

        guard Self.framesMatch(elementFrame, item.bounds, tolerance: frameMatchTolerance) else {
            throw ActivationError.frameMismatch
        }

        let snapshot = ClickReactionVerifier.snapshot(for: item)
        let worked = Self.performFirstEffectiveAction(
            leftClickActions,
            perform: { (try? element.performAction($0)) != nil },
            didReact: { ClickReactionVerifier.reactionSoFar(against: snapshot)?.didReact == true }
        )
        guard worked else {
            throw ActivationError.actionFailed
        }
    }

    /// Accessibility actions that preserve ordinary left-click semantics.
    ///
    /// Not AXShowMenu: Apple status items treat it as a right click.
    static nonisolated let leftClickActions: [Action] = [.press]

    /// Performs actions in order, stopping at the first one that has an
    /// effect.
    ///
    /// An observed reaction also counts: an action that opens a modal menu
    /// can time out while working. Treating that as failure re-activates the
    /// item and the menu flashes shut (#924).
    ///
    /// Generic so it can be tested without an accessibility server.
    static nonisolated func performFirstEffectiveAction<A>(
        _ actions: [A],
        perform: (A) -> Bool,
        didReact: () -> Bool
    ) -> Bool {
        for action in actions {
            if perform(action) {
                return true
            }
            if didReact() {
                return true
            }
        }
        return false
    }

    /// Hit-tests the item's center (same space as MenuBarItem.bounds), then
    /// falls back to the owning app's extras menu bar child containing it.
    private static func resolveElement(for item: MenuBarItem) -> UIElement? {
        let center = item.bounds.center

        try? systemWideElement.setMessagingTimeout(messagingTimeout)
        if let hit = AXHelpers.element(at: center) {
            try? hit.setMessagingTimeout(messagingTimeout)
            return hit
        }

        // sourcePID may not have resolved yet.
        let pid = item.sourcePID ?? item.ownerPID
        guard
            let runningApp = NSRunningApplication(processIdentifier: pid),
            let app = AXHelpers.application(for: runningApp)
        else {
            return nil
        }
        try? app.setMessagingTimeout(messagingTimeout)

        guard let extrasMenuBar = AXHelpers.extrasMenuBar(for: app) else {
            return nil
        }

        let children = AXHelpers.children(for: extrasMenuBar)
        let frames = children.map { AXHelpers.frame(for: $0) ?? .null }
        guard let index = Self.candidateIndex(inFrames: frames, containing: center) else {
            return nil
        }
        return children[index]
    }

    /// Index of the first frame containing `point`.
    static nonisolated func candidateIndex(inFrames frames: [CGRect], containing point: CGPoint) -> Int? {
        frames.firstIndex { $0.contains(point) }
    }

    static nonisolated func framesMatch(_ candidate: CGRect, _ target: CGRect, tolerance: CGFloat) -> Bool {
        candidate.insetBy(dx: -tolerance, dy: -tolerance).intersects(target)
    }
}
