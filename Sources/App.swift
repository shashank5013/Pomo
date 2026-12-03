import AppKit
import Combine
import SwiftUI

@MainActor
final class TimerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { orderOut(sender) }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let state: FocusState
    let parkingLot: ParkingLotState
    private(set) var statusItem: NSStatusItem?
    private(set) var panel: TimerPanel?
    private let placement: WindowPlacement
    private let showOnLaunch: Bool
    private let playSound: Bool
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var parkingSubscription: AnyCancellable?

    init(state: FocusState = FocusState(), defaults: UserDefaults = .standard,
         showOnLaunch: Bool = true, playSound: Bool = true) {
        self.state = state
        self.parkingLot = ParkingLotState(defaults: defaults)
        self.placement = WindowPlacement(defaults: defaults)
        self.showOnLaunch = showOnLaunch
        self.playSound = playSound
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        item.button?.target = self
        item.button?.action = #selector(statusClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        item.button?.imagePosition = .imageLeading
        refresh()
        let completed = checkTimer()
        if showOnLaunch && !state.isRunning && !completed { showPanel(activate: true) }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.checkTimer() }
        }
        timer.tolerance = 0.15
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        parkingSubscription = parkingLot.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.resizePanel() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { _ = self?.checkTimer() }
            }
    }

    @discardableResult func checkTimer(at date: Date = Date()) -> Bool {
        let completed = state.tick(at: date)
        refresh()
        if completed {
            if panel?.isVisible != true { parkingLot.isShowing = false }
            if playSound { NSSound(named: "Glass")?.play() }
            showPanel(activate: false)
        }
        return completed
    }

    @objc private func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "Show Pomo", action: #selector(openPanel), keyEquivalent: "")
            if state.isRunning || state.mode == .paused {
                menu.addItem(withTitle: state.isRunning ? "Pause timer" : "Resume timer",
                             action: #selector(menuPrimary), keyEquivalent: "")
            }
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit Pomo", action: #selector(quitApp), keyEquivalent: "q")
            for item in menu.items { item.target = self }
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else { togglePanel() }
    }

    @objc func openPanel() { showPanel(activate: true) }
    @objc private func menuPrimary() { primary() }
    @objc private func quitApp() { NSApp.terminate(nil) }

    func togglePanel() {
        if checkTimer() { return }
        if panel?.isVisible == true { hidePanel() }
        else { showPanel(activate: true) }
    }

    func primary(at date: Date = Date()) {
        panel?.makeFirstResponder(nil)
        if checkTimer(at: date) { return }
        if state.isRunning {
            state.pause(at: date)
            refresh()
        } else {
            state.start(at: date)
            refresh()
            hidePanel()
        }
    }

    func stop(at date: Date = Date()) {
        state.stop(at: date)
        refresh()
    }

    func showPanel(activate: Bool) {
        if panel == nil {
            let view = TimerView(state: state, parkingLot: parkingLot,
                primary: { [weak self] in self?.primary() },
                stop: { [weak self] in self?.stop() },
                hide: { [weak self] in self?.hidePanel() },
                quit: { NSApp.terminate(nil) })
            let hosting = NSHostingView(rootView: view)
            let size = hosting.fittingSize
            hosting.frame = NSRect(origin: .zero, size: size)
            let panel = TimerPanel(contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.title = "Pomo"
            panel.contentView = hosting
            panel.setContentSize(size)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.isMovableByWindowBackground = true
            panel.delegate = self
            self.panel = panel
            positionPanel()
        }
        resizePanel()
        if activate { panel?.makeKeyAndOrderFront(nil) }
        else { panel?.orderFrontRegardless() }
    }

    func hidePanel() {
        panel?.makeFirstResponder(nil)
        panel?.orderOut(nil)
    }

    private func positionPanel() {
        guard let panel, let screen = statusItem?.button?.window?.screen ?? NSScreen.main else { return }
        panel.setFrameOrigin(placement.origin(for: "timerPosition", size: panel.frame.size,
            screens: NSScreen.screens.map(\.visibleFrame), fallback: screen.visibleFrame))
    }

    private func resizePanel() {
        guard let panel, let view = panel.contentView else { return }
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        if abs(panel.frame.height - size.height) > 0.5 {
            let top = panel.frame.maxY
            panel.setContentSize(size)
            let visible = panel.screen?.visibleFrame
            let y = max(visible?.minY ?? (top - size.height), min(top, visible?.maxY ?? top) - size.height)
            panel.setFrameOrigin(NSPoint(x: panel.frame.minX, y: y))
        }
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel, (notification.object as? NSWindow) === panel else { return }
        placement.save(topLeft: NSPoint(x: panel.frame.minX, y: panel.frame.maxY), for: "timerPosition")
    }

    func refresh() {
        guard let button = statusItem?.button else { return }
        let color = state.phase == .focus ? NSColor(calibratedRed: 0.95, green: 0.57, blue: 0.41, alpha: 1) : NSColor.systemGreen
        let symbol = state.phase == .focus ? "circle.lefthalf.filled" : "leaf.fill"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Pomo")?
            .withSymbolConfiguration(.init(paletteColors: [color]))
        image?.isTemplate = false
        button.image = image
        switch state.mode {
        case .ready: button.title = ""
        case .running: button.title = " " + state.countdown
        case .paused: button.title = " Ⅱ " + state.countdown
        case .completed: button.title = " Done"
        }
        let label = state.phase == .focus ? "Focus" : "Break"
        button.toolTip = "Pomo · \(label) · \(state.mode.rawValue)\nFocus today: \(FocusState.durationLabel(state.focusSeconds(on: state.now)))\nClick to show or hide. Right-click for options."
        button.setAccessibilityLabel("Pomo, \(label), \(state.mode.rawValue), \(state.countdown)")
        if panel?.isVisible == true { resizePanel() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel(activate: true)
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        parkingSubscription?.cancel()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        hidePanel()
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
    }
}

@main
enum PomoApp {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--verify") { Verification.run(); return }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if let index = CommandLine.arguments.firstIndex(of: "--render-previews"),
           CommandLine.arguments.indices.contains(index + 1) {
            Verification.renderPreviews(to: CommandLine.arguments[index + 1]); return
        }
        if CommandLine.arguments.contains("--smoke-test") { Verification.smokeTest(app: app); return }
        if let identifier = Bundle.main.bundleIdentifier,
           let existing = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
               .first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            existing.activate(options: [])
            return
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
