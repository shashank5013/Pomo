import AppKit
import SwiftUI

@MainActor
enum Verification {
    static func run() {
        let suite = "local.pomo.verification.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = Date(timeIntervalSince1970: 1_780_000_000)
        let state = FocusState(defaults: defaults, now: start)
        var count = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            let passed = condition()
            if !passed { fatalError(message) }
            count += 1
        }
        func near(_ value: Double, _ expected: Double) -> Bool { abs(value - expected) < 0.001 }
        check(state.snapshot.focusMinutes == 25 && state.snapshot.breakMinutes == 5, "Default rhythm")
        check(state.mode == .ready && state.phase == .focus, "Initial state")
        check(state.countdown == "25:00" && state.progress == 0, "Initial timer")
        check(state.focusSeconds() == 0 && state.todaySessions == 0, "Initial stats")
        check(state.canEdit && state.primaryLabel == "Start focus", "Ready controls")
        state.setMinutes(focus: 0, rest: 1000)
        check(state.snapshot.focusMinutes == 1 && state.snapshot.breakMinutes == 60, "Input limits")
        state.setMinutes(focus: 500, rest: -5)
        check(state.snapshot.focusMinutes == 180 && state.snapshot.breakMinutes == 1, "Other input limits")
        state.setMinutes(focus: 2, rest: 1)
        check(state.remaining == 120, "Changing duration updates timer")
        let loaded = FocusState(defaults: defaults, now: start)
        check(loaded.snapshot.focusMinutes == 2 && loaded.snapshot.breakMinutes == 1, "Saved settings")
        state.start(at: start)
        check(state.isRunning && !state.canEdit && state.snapshot.isValid, "Started state")
        state.start(at: start.addingTimeInterval(1))
        check(state.snapshot.deadline == start.addingTimeInterval(120), "Duplicate start cannot replace timer")
        state.select(.rest)
        state.setMinutes(focus: 10)
        check(state.phase == .focus && state.snapshot.focusMinutes == 2, "Running timer cannot be edited")
        check(!state.tick(at: start.addingTimeInterval(60.1)), "No early completion")
        check(state.countdown == "01:00", "Round countdown up")
        check(near(state.progress, 60.1 / 120), "Progress from deadline")
        check(near(state.focusSeconds(), 60.1), "Live total")
        let running = FocusState(defaults: defaults, now: start.addingTimeInterval(60))
        check(running.isRunning && running.remaining == 60, "Running timer restores")
        check(running.focusSeconds() == 60, "Restored live total")
        state.pause(at: start.addingTimeInterval(61))
        check(state.mode == .paused && state.remaining == 59, "Pause freezes remaining")
        check(state.focusSeconds() == 61, "Pause saves actual focused seconds")
        check(state.snapshot.isValid && state.snapshot.deadline == nil, "Paused persistence shape")
        check(FocusState(defaults: defaults, now: start).mode == .paused, "Pause restores")
        check(!state.tick(at: start.addingTimeInterval(500)), "Pause never completes itself")
        check(state.remaining == 59 && state.focusSeconds() == 61, "Paused time excluded")
        state.start(at: start.addingTimeInterval(500))
        check(state.snapshot.deadline == start.addingTimeInterval(559), "Resume uses remaining time")
        check(!state.tick(at: start.addingTimeInterval(558.9)), "Final fraction does not complete early")
        check(state.countdown == "00:01", "Final fraction is visible")
        check(state.tick(at: start.addingTimeInterval(559)), "Completes at deadline")
        check(state.mode == .completed && state.progress == 1 && state.countdown == "00:00", "Completed timer")
        check(state.focusSeconds() == 120 && state.todaySessions == 1, "Completion counts once")
        check(!state.tick(at: start.addingTimeInterval(10000)), "No duplicate completion or auto-cycle")
        check(state.focusSeconds() == 120 && state.snapshot.completedFocus.count == 1, "No duplicate credit")
        check(state.primaryLabel == "Start break · 1 min", "Next phase action")
        check(state.title == "Beautifully done.", "Focus completion title")
        let completed = FocusState(defaults: defaults, now: start.addingTimeInterval(600))
        check(completed.mode == .completed && completed.focusSeconds() == 120, "Completed history restores")
        state.start(at: start.addingTimeInterval(1000))
        check(state.phase == .rest && state.remaining == 60, "Advance to configured break")
        check(state.title == "A little room to breathe.", "Break title")
        state.pause(at: start.addingTimeInterval(1020))
        check(state.focusSeconds() == 120, "Break excluded from focus")
        check(state.mode == .paused && state.primaryLabel == "Resume break", "Paused break action")
        state.start(at: start.addingTimeInterval(1030))
        check(state.tick(at: start.addingTimeInterval(1070)), "Break completes after resume")
        check(state.focusSeconds() == 120 && state.snapshot.completedFocus.count == 1, "Break excluded from sessions")
        check(state.primaryLabel == "Start focus · 2 min" && state.title == "Ready when you are.", "Break completion action")
        state.start(at: start.addingTimeInterval(1100))
        check(state.phase == .focus && state.remaining == 120, "Return to focus")
        state.stop(at: start.addingTimeInterval(1130))
        check(state.mode == .ready && state.remaining == 120, "Stop resets timer")
        check(state.focusSeconds() == 150 && state.snapshot.completedFocus.count == 1, "Partial focus credited, no completed session")
        state.stop(at: start.addingTimeInterval(1200))
        check(state.focusSeconds() == 150, "Repeated stop cannot duplicate credit")
        state.pause(at: start.addingTimeInterval(1200))
        check(state.mode == .ready, "Pausing ready is harmless")
        state.select(.rest)
        check(state.phase == .rest && state.remaining == 60, "Select a standalone break")
        state.setMinutes(rest: 3)
        check(state.remaining == 180, "Break duration updates")
        state.start(at: start.addingTimeInterval(1200))
        state.stop(at: start.addingTimeInterval(1230))
        check(state.focusSeconds() == 150, "Stopped break excluded")
        state.select(.focus)
        state.start(at: start.addingTimeInterval(2000))
        let relaunch = FocusState(defaults: defaults, now: start.addingTimeInterval(10000))
        check(relaunch.tick(at: start.addingTimeInterval(10000)), "Overdue relaunch completes once")
        check(relaunch.focusSeconds() == 270, "Late wake capped at deadline")
        check(relaunch.snapshot.completedFocus.last == start.addingTimeInterval(2120), "Actual completion timestamp")
        check(!relaunch.tick(at: start.addingTimeInterval(20000)), "No completion burst after sleep")
        check(FocusState.durationLabel(0) == "0m", "Zero label")
        check(FocusState.durationLabel(1) == "<1m", "Sub-minute label")
        check(FocusState.durationLabel(1500) == "25m", "Minutes label")
        check(FocusState.durationLabel(5460) == "1h 31m", "Hours label")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let midnight = calendar.startOfDay(for: start).addingTimeInterval(86400)
        defaults.removeObject(forKey: FocusState.storageKey)
        let overnight = FocusState(defaults: defaults, now: midnight.addingTimeInterval(-30))
        overnight.setMinutes(focus: 1)
        overnight.start(at: midnight.addingTimeInterval(-30))
        _ = overnight.tick(at: midnight.addingTimeInterval(30))
        check(overnight.focusSeconds() == 60, "Midnight total")
        check(overnight.focusSeconds(on: midnight.addingTimeInterval(-1), calendar: calendar) == 30, "Previous day allocation")
        check(overnight.focusSeconds(on: midnight, calendar: calendar) == 30, "Next day allocation")
        check(overnight.focusSeconds(on: midnight.addingTimeInterval(86400), calendar: calendar) == 0, "Other days excluded")
        var invalid = FocusSnapshot()
        invalid.focusMinutes = -1
        check(!invalid.isValid, "Reject invalid settings")
        invalid = FocusSnapshot(); invalid.mode = .running
        check(!invalid.isValid, "Reject missing running deadline")
        invalid = FocusSnapshot(); invalid.remaining = .nan
        check(!invalid.isValid, "Reject non-finite timing")
        defaults.set(Data("broken".utf8), forKey: FocusState.storageKey)
        let recovered = FocusState(defaults: defaults, now: start)
        check(recovered.recoveryMessage != nil && recovered.remaining == 1500, "Safe corrupt-data recovery")
        check(defaults.data(forKey: "focusSnapshot.recovery") == Data("broken".utf8), "Keep original recovery copy")
        let placement = WindowPlacement(defaults: defaults)
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = NSSize(width: 336, height: 420)
        placement.save(topLeft: NSPoint(x: 100, y: 850), for: "testPosition")
        check(placement.origin(for: "testPosition", size: size, screens: [screen], fallback: screen) == NSPoint(x: 100, y: 430), "Saved window position")
        placement.save(topLeft: NSPoint(x: 10000, y: 10000), for: "testPosition")
        let origin = placement.origin(for: "testPosition", size: size, screens: [screen], fallback: screen)
        check(screen.contains(NSRect(origin: origin, size: size)), "Disconnected display clamps window")
        let parkingChecks = verifyParkingLot(defaults: defaults, start: start)
        print("PASS: \(count + parkingChecks) timer, focus accounting, persistence, parking lot, recovery and position checks")
    }

    private static func verifyParkingLot(defaults: UserDefaults, start: Date) -> Int {
        var count = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            let passed = condition()
            if !passed { fatalError(message) }
            count += 1
        }
        defaults.removeObject(forKey: FocusState.storageKey)
        let timer = FocusState(defaults: defaults, now: start)
        timer.start(at: start)
        timer.pause(at: start.addingTimeInterval(30))
        let originalFocus = defaults.data(forKey: FocusState.storageKey)
        let parking = ParkingLotState(defaults: defaults)
        check(parking.tasks.isEmpty && parking.openCount == 0 && !parking.isShowing, "New parking lot")
        check(!parking.add(" \n\t "), "Ignore blank tasks")
        check(parking.add("  Follow up on that idea  \n", at: start), "Add a thought")
        check(parking.tasks[0].title == "Follow up on that idea", "Trim task title")
        let first = parking.tasks[0].id
        check(parking.tasks[0].createdAt == start && !parking.tasks[0].isComplete, "New task metadata")
        check(parking.add("Book an appointment", at: start), "Second task")
        let second = parking.tasks[1].id
        check(parking.openCount == 2 && parking.completedCount == 0, "Open task counts")
        parking.setComplete(true, id: first)
        check(parking.openCount == 1 && parking.completedCount == 1, "Checkbox completes task")
        check(parking.orderedTasks.map(\.id) == [second, first], "Open tasks before completed")
        parking.setComplete(true, id: first)
        check(parking.tasks.count == 2 && parking.completedCount == 1, "Completion is idempotent")
        let restored = ParkingLotState(defaults: defaults)
        check(restored.tasks == parking.tasks, "Tasks and checkboxes persist")
        parking.setComplete(false, id: first)
        check(parking.openCount == 2 && parking.orderedTasks.first?.id == first, "Uncheck restores task")
        check(parking.rename(id: first, title: "  Read that paper  "), "Edit task")
        check(parking.tasks[0].title == "Read that paper", "Edit trims whitespace")
        check(!parking.rename(id: first, title: "  ") && parking.tasks[0].title == "Read that paper", "Empty edit preserves title")
        check(!parking.rename(id: UUID(), title: "Unknown"), "Unknown edit is harmless")
        check(parking.rename(id: first, title: "Read that paper"), "Unchanged rename")
        check(parking.tasks[0].body.isEmpty, "New tasks have an empty notes body")
        let notes = "An idea worth keeping 🌿\n\nNext steps:\n• Read the paper\n• Make a small prototype"
        parking.setBody(id: first, body: notes)
        check(parking.tasks[0].body == notes, "Notes preserve Unicode, whitespace and paragraphs")
        check(ParkingLotState(defaults: defaults).tasks[0].body == notes, "Notes autosave across launches")
        parking.openTask(id: first)
        check(parking.selectedTask?.id == first && parking.isShowing, "Open task details")
        check(parking.selectedTask?.body == notes, "Task detail has saved notes")
        parking.openTask(id: UUID())
        check(parking.selectedTask?.id == first, "Unknown task cannot replace current detail")
        parking.showTaskList()
        check(parking.selectedTask == nil && parking.selectedTaskID == nil, "Return to task list")
        parking.setBody(id: UUID(), body: "Unknown")
        check(parking.tasks[0].body == notes, "Unknown notes edit is harmless")
        parking.setBody(id: first, body: String(repeating: "🌿", count: ParkingLotState.bodyLimit + 1))
        check(parking.tasks[0].body.count == ParkingLotState.bodyLimit, "Unicode-safe notes limit")
        parking.setBody(id: first, body: "")
        check(ParkingLotState(defaults: defaults).tasks[0].body.isEmpty, "Clearing notes persists")
        parking.setBody(id: first, body: notes)
        parking.setBody(id: first, body: notes)
        check(parking.tasks[0].title == "Read that paper" && parking.tasks[0].body == notes,
            "Notes updates preserve the title")
        parking.setComplete(true, id: UUID())
        check(parking.openCount == 2, "Unknown checkbox is harmless")
        parking.isShowing = true
        check(parking.isShowing && parking.tasks.count == 2, "Opening parking tab preserves tasks")
        parking.isShowing = false
        check(!parking.isShowing && !ParkingLotState(defaults: defaults).isShowing, "Timer is the initial tab")
        check(parking.add(String(repeating: "🌿", count: 700)), "Unicode task")
        check(parking.tasks.last!.title.count == ParkingLotState.titleLimit, "Unicode-safe length limit")
        parking.setComplete(true, id: first)
        parking.clearCompleted()
        check(parking.tasks.count == 2 && !parking.tasks.contains(where: { $0.id == first }), "Clear only completed tasks")
        parking.delete(id: second)
        check(parking.tasks.count == 1 && parking.tasks[0].id != second, "Delete only selected task")
        parking.delete(id: UUID())
        check(parking.tasks.count == 1, "Unknown deletion is harmless")
        parking.clearCompleted()
        check(parking.tasks.count == 1, "Clearing done keeps open tasks")
        check(defaults.data(forKey: FocusState.storageKey) == originalFocus, "Tasks never overwrite timer or focus history")
        check(FocusState(defaults: defaults, now: start).focusSeconds() == 30, "Existing focus history survives extension")
        let selected = parking.tasks[0].id
        parking.openTask(id: selected)
        parking.delete(id: selected)
        check(parking.selectedTaskID == nil && parking.tasks.isEmpty, "Deleting a selected task returns to list")

        let legacy = ParkingTask(id: UUID(), title: "Previously saved task", isComplete: true, createdAt: start)
        let encoded = try! JSONEncoder().encode([legacy])
        var oldFormat = try! JSONSerialization.jsonObject(with: encoded) as! [[String: Any]]
        oldFormat[0].removeValue(forKey: "body")
        defaults.set(try! JSONSerialization.data(withJSONObject: oldFormat), forKey: ParkingLotState.storageKey)
        let migrated = ParkingLotState(defaults: defaults)
        check(migrated.recoveryMessage == nil && migrated.tasks.count == 1, "Load tasks saved before notes existed")
        check(migrated.tasks[0].id == legacy.id && migrated.tasks[0].title == legacy.title &&
            migrated.tasks[0].createdAt == start && migrated.tasks[0].isComplete,
            "Migration preserves task identity, title, timestamp and checkbox")
        check(migrated.tasks[0].body.isEmpty, "Legacy task gets an empty notes body")
        migrated.openTask(id: legacy.id)
        migrated.setBody(id: legacy.id, body: notes)
        check(ParkingLotState(defaults: defaults).tasks[0].body == notes, "Legacy task accepts and saves notes")
        check(migrated.tasks[0].isComplete, "Writing notes preserves completion")
        migrated.clearCompleted()
        check(migrated.tasks.isEmpty && migrated.selectedTaskID == nil, "Clearing a completed detail returns to list")
        check(defaults.data(forKey: FocusState.storageKey) == originalFocus, "Notes migration never changes focus history")
        defaults.set(Data("bad tasks".utf8), forKey: ParkingLotState.storageKey)
        let recovered = ParkingLotState(defaults: defaults)
        check(recovered.tasks.isEmpty && recovered.recoveryMessage != nil, "Corrupt tasks recover safely")
        check(defaults.data(forKey: "parkingLot.tasks.recovery") == Data("bad tasks".utf8), "Keep tasks recovery copy")
        check(defaults.data(forKey: FocusState.storageKey) == originalFocus, "Task recovery preserves focus history")
        let duplicate = ParkingTask(id: UUID(), title: "Duplicate", isComplete: false, createdAt: start)
        defaults.set(try! JSONEncoder().encode([duplicate, duplicate]), forKey: ParkingLotState.storageKey)
        check(ParkingLotState(defaults: defaults).recoveryMessage != nil, "Reject duplicate task identities")
        return count
    }

    static func renderPreviews(to path: String) {
        try! FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        let suite = "local.pomo.previews.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = Date()
        let state = FocusState(defaults: defaults, now: start)
        let parking = ParkingLotState(defaults: defaults)
        func view() -> TimerView {
            TimerView(state: state, parkingLot: parking, primary: {}, stop: {}, hide: {}, quit: {}, forceOpaque: true)
        }
        saveImage(view(), to: path + "/Focus.png")
        parking.isShowing = true
        saveImage(view(), to: path + "/ParkingLot-Empty.png")
        parking.add("Look up the idea I just had")
        parking.add("Book a dentist appointment")
        parking.add("Reply to the design thread")
        parking.setComplete(true, id: parking.tasks[2].id)
        saveImage(view(), to: path + "/ParkingLot.png")
        let detailID = parking.tasks[0].id
        parking.openTask(id: detailID)
        saveImage(view(), to: path + "/TaskDetail-Empty.png")
        parking.setBody(id: detailID, body: "Explore the idea after this focus session.\n\nA little context\nWhat problem would it solve? Is there a smaller version I could try?\n\nNext steps\n• Find one useful reference\n• Sketch a first version\n• Set aside a focus block")
        saveImage(view(), to: path + "/TaskDetail.png")
        parking.showTaskList()
        parking.isShowing = false
        state.start(at: start)
        _ = state.tick(at: start.addingTimeInterval(540))
        saveImage(view(), to: path + "/Running.png")
        parking.isShowing = true
        saveImage(view(), to: path + "/ParkingLot-Running.png")
        state.pause(at: start.addingTimeInterval(540))
        saveImage(view(), to: path + "/ParkingLot-Paused.png")
        parking.isShowing = false
        saveImage(view(), to: path + "/Paused.png")
        state.start(at: start.addingTimeInterval(540))
        _ = state.tick(at: start.addingTimeInterval(1500))
        saveImage(view(), to: path + "/Complete.png")
        parking.isShowing = true
        saveImage(view(), to: path + "/ParkingLot-Complete.png")
        parking.isShowing = false
        state.start(at: start.addingTimeInterval(1501))
        _ = state.tick(at: start.addingTimeInterval(1561))
        saveImage(view(), to: path + "/Break.png")
        parking.isShowing = true
        saveImage(view(), to: path + "/ParkingLot-Break.png")
        parking.isShowing = false
        let icon = ZStack {
            RoundedRectangle(cornerRadius: 220).fill(LinearGradient(
                colors: [Color(red: 1, green: 0.85, blue: 0.75), Color(red: 0.97, green: 0.65, blue: 0.49)],
                startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().stroke(PomoPalette.accent(.focus).opacity(0.15), lineWidth: 35).frame(width: 590, height: 590)
            Circle().trim(from: 0, to: 0.75)
                .stroke(PomoPalette.accent(.focus), style: StrokeStyle(lineWidth: 35, lineCap: .round))
                .frame(width: 590, height: 590).rotationEffect(.degrees(-90))
            Image(systemName: "sun.max").font(.system(size: 240, weight: .ultraLight))
                .foregroundStyle(PomoPalette.accent(.focus))
        }.frame(width: 1024, height: 1024).padding(40)
        saveImage(icon, to: path + "/AppIcon.png")
        print("PASS: rendered peach focus, lavender task list/details, empty notes, paused, completed and mint break screens")
    }

    private static func saveImage<V: View>(_ view: V, to path: String) {
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: .aqua)
        let size = hosting.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        window.display()
        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            fatalError("Could not capture \(path)")
        }
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            fatalError("Could not render \(path)")
        }
        try! data.write(to: URL(fileURLWithPath: path))
        window.orderOut(nil)
    }

    static func smokeTest(app: NSApplication) {
        let suite = "local.pomo.smoke.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let state = FocusState(defaults: defaults)
        let delegate = AppDelegate(state: state, defaults: defaults, showOnLaunch: false, playSound: false)
        app.delegate = delegate
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            delegate.togglePanel()
            guard let panel = delegate.panel, let content = panel.contentView else { fatalError("Panel did not open") }
            precondition(panel.isVisible && panel.canBecomeKey && !panel.isOpaque, "Native editable translucent panel")
            precondition(panel.frame.width == 336 && panel.frame.height < 720, "Compact panel dimensions")
            precondition(abs(content.bounds.height - content.fittingSize.height) < 1 &&
                content.bounds.width == content.fittingSize.width,
                "Panel fits all content: \(content.bounds.size), fitting \(content.fittingSize)")
            precondition(delegate.statusItem?.button?.image != nil, "Menu bar icon missing")
            precondition(panel.collectionBehavior.contains(.fullScreenAuxiliary), "Fullscreen support")
            let timerHeight = panel.frame.height
            clickTab(in: panel, x: 230)
            delegate.refresh()
            precondition(delegate.parkingLot.isShowing, "Parking lot tab opens")
            precondition(panel.frame.height < 560, "Dedicated task tab stays compact")
            clickTab(in: panel, x: 54)
            delegate.refresh()
            precondition(!delegate.parkingLot.isShowing && state.phase == .focus, "Focus tab returns to timer")
            precondition(abs(panel.frame.height - timerHeight) < 1, "Task list is separate from timer layout")
            clickTab(in: panel, x: 125)
            delegate.refresh()
            precondition(state.phase == .rest, "Break tab selects break")
            clickTab(in: panel, x: 54)
            delegate.refresh()
            verifyDrag(in: panel, delegate: delegate)
            let movedOrigin = panel.frame.origin
            delegate.hidePanel()
            delegate.togglePanel()
            precondition(panel.isVisible && panel.frame.origin == movedOrigin, "Menu bar restores moved window")
            state.setMinutes(focus: 1, rest: 1)
            let start = Date()
            delegate.primary(at: start)
            precondition(state.isRunning && !panel.isVisible, "Start must hide panel")
            precondition(delegate.statusItem?.button?.title == " 01:00", "Menu bar countdown")
            delegate.togglePanel()
            precondition(panel.isVisible, "Menu bar reveals running timer")
            let deadline = state.snapshot.deadline
            clickTab(in: panel, x: 230)
            delegate.refresh()
            precondition(delegate.parkingLot.isShowing && state.snapshot.deadline == deadline,
                "Task tab opens during focus without changing the deadline")
            clickTab(in: panel, x: 54)
            delegate.refresh()
            precondition(!delegate.parkingLot.isShowing && state.snapshot.deadline == deadline,
                "Running focus tab remains available from parking lot")
            clickTab(in: panel, x: 230)
            delegate.refresh()
            verifyTaskEntry(in: panel, parking: delegate.parkingLot)
            let taskID = delegate.parkingLot.tasks[0].id
            clickContent(in: panel, x: 150, top: 224)
            delegate.refresh()
            precondition(delegate.parkingLot.selectedTaskID == taskID, "Clicking a task opens its detail view")
            verifyTaskDetailEditing(in: panel, parking: delegate.parkingLot, defaults: defaults)
            clickContent(in: panel, x: 55, top: 122)
            delegate.refresh()
            precondition(delegate.parkingLot.selectedTaskID == nil && state.snapshot.deadline == deadline,
                "Back to all tasks keeps the running timer")
            clickContent(in: panel, x: 36, top: 224)
            delegate.refresh()
            precondition(delegate.parkingLot.tasks[0].isComplete && delegate.parkingLot.selectedTaskID == nil,
                "Checkbox completes a task without opening details")
            clickContent(in: panel, x: 150, top: 224)
            delegate.refresh()
            precondition(delegate.parkingLot.selectedTask?.body == "Capture the idea.\n\nNext step: review after this focus block.",
                "Reopening task keeps edited notes")
            clickTab(in: panel, x: 230)
            delegate.refresh()
            precondition(state.isRunning && state.snapshot.deadline == deadline && panel.isVisible,
                "Capturing and checking tasks must not change or hide the timer")
            precondition(ParkingLotState(defaults: defaults).tasks[0].title == "Follow up after this session",
                "Native task changes persist")
            for index in 1...20 { delegate.parkingLot.add("Thought \(index)") }
            delegate.refresh()
            precondition(panel.frame.height < 720, "Long task lists stay bounded")
            delegate.primary(at: start.addingTimeInterval(10))
            precondition(state.mode == .paused && panel.isVisible, "Pause keeps panel visible")
            delegate.primary(at: start.addingTimeInterval(20))
            precondition(state.isRunning && !panel.isVisible, "Resume hides panel")
            _ = delegate.checkTimer(at: start.addingTimeInterval(70))
            precondition(state.mode == .completed && panel.isVisible && !delegate.parkingLot.isShowing,
                "Hidden completion reveals timer tab")
            precondition(!panel.isKeyWindow, "Automatic completion must not take keyboard focus")
            precondition(state.focusSeconds() == 60, "Focus total in native flow")
            delegate.primary(at: start.addingTimeInterval(71))
            precondition(state.phase == .rest && !panel.isVisible, "Start break hides panel")
            precondition(delegate.statusItem?.button?.image?.accessibilityDescription == "Pomo", "Break menu icon")
            _ = delegate.checkTimer(at: start.addingTimeInterval(131))
            precondition(panel.isVisible && state.mode == .completed, "Break completion returns panel")
            precondition(state.focusSeconds() == 60, "Native break excluded from total")
            precondition(abs(content.bounds.height - content.fittingSize.height) < 1 &&
                content.bounds.width == content.fittingSize.width, "Completion content fits")
            delegate.stop()
            precondition(state.mode == .ready, "Native stop flow")
            delegate.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
            defaults.removePersistentDomain(forName: suite)
            print("PASS: native task opening, title/notes autosave, back navigation, independent checkboxes, timer flow, menu bar, dragging and saved focus totals")
            exit(0)
        }
        withExtendedLifetime(delegate) { app.run() }
    }

    private static func verifyDrag(in window: NSWindow, delegate: AppDelegate) {
        window.contentView!.layoutSubtreeIfNeeded()
        func surfaces(_ view: NSView) -> [WindowDragView] {
            if let area = view as? WindowDragView { return [area] }
            return view.subviews.flatMap { surfaces($0) }
        }
        let areas = surfaces(window.contentView!)
        precondition(areas.count >= 3, "Header, title and timer drag surfaces")
        for area in areas {
            let original = window.frame.origin
            let point = area.convert(NSPoint(x: area.bounds.midX, y: area.bounds.midY), to: nil)
            let root = window.contentView!
            let hit = root.superview!.convert(point, from: nil)
            precondition(root.hitTest(hit) === area, "Drag surface must receive pointer events")
            func event(_ type: NSEvent.EventType, _ location: NSPoint) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: location, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            }
            area.mouseDown(with: event(.leftMouseDown, point))
            area.mouseDragged(with: event(.leftMouseDragged, NSPoint(x: point.x - 32, y: point.y - 24)))
            precondition(abs(window.frame.minX - (original.x - 32)) < 0.5 &&
                         abs(window.frame.minY - (original.y - 24)) < 0.5, "Pointer drag delta")
            area.mouseUp(with: event(.leftMouseUp, point))
        }
        delegate.windowDidMove(Notification(name: NSWindow.didMoveNotification, object: window))
    }

    private static func clickTab(in window: NSWindow, x: CGFloat) {
        clickContent(in: window, x: x, top: 77)
    }

    private static func clickContent(in window: NSWindow, x: CGFloat, top: CGFloat) {
        guard let content = window.contentView else { fatalError("Missing content") }
        content.layoutSubtreeIfNeeded()
        let y: CGFloat = content.isFlipped ? top : content.bounds.height - top
        let point = content.convert(NSPoint(x: x, y: y), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
            window.sendEvent(event)
        }
    }

    private static func verifyTaskEntry(in window: NSWindow, parking: ParkingLotState) {
        window.contentView!.layoutSubtreeIfNeeded()
        func textFields(_ view: NSView) -> [NSTextField] {
            if let field = view as? NSTextField { return [field] }
            return view.subviews.flatMap { textFields($0) }
        }
        guard let field = textFields(window.contentView!).first(where: {
            $0.placeholderString == "Something to come back to…"
        }) else { fatalError("Native task input missing") }
        window.makeKeyAndOrderFront(nil)
        precondition(window.makeFirstResponder(field), "Task input accepts keyboard focus")
        guard let editor = field.currentEditor() as? NSTextView else { fatalError("Task editor missing") }
        editor.insertText("Remember to follow up", replacementRange: editor.selectedRange())
        let count = parking.tasks.count
        let enter = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)!
        window.sendEvent(enter)
        precondition(parking.tasks.count == count + 1 && parking.tasks.last?.title == "Remember to follow up",
            "Return adds a typed task")
        window.contentView!.layoutSubtreeIfNeeded()
        precondition(field.stringValue.isEmpty, "Task capture clears the input")
        window.makeFirstResponder(nil)
    }

    private static func verifyTaskDetailEditing(in window: NSWindow, parking: ParkingLotState, defaults: UserDefaults) {
        guard let content = window.contentView else { fatalError("Missing task detail") }
        func descendants<T: NSView>(_ view: NSView, of type: T.Type) -> [T] {
            (view as? T).map { [$0] } ?? view.subviews.flatMap { descendants($0, of: type) }
        }
        content.layoutSubtreeIfNeeded()
        guard let title = descendants(content, of: NSTextField.self).first(where: { $0.placeholderString == "Task title" }) else {
            fatalError("Task detail title input missing")
        }
        precondition(window.makeFirstResponder(title), "Task title accepts editing")
        guard let titleEditor = title.currentEditor() as? NSTextView else { fatalError("Missing title editor") }
        titleEditor.insertText("Follow up after this session",
            replacementRange: NSRange(location: 0, length: titleEditor.string.utf16.count))
        content.layoutSubtreeIfNeeded()
        precondition(parking.selectedTask?.title == "Follow up after this session", "Title edits autosave")
        guard let notes = descendants(content, of: NSTextView.self).first(where: { $0.isEditable && !$0.isFieldEditor }) else {
            fatalError("Task notes editor missing")
        }
        precondition(window.makeFirstResponder(notes), "Task notes accept editing")
        let text = "Capture the idea.\n\nNext step: review after this focus block."
        notes.insertText(text, replacementRange: NSRange(location: 0, length: notes.string.utf16.count))
        content.layoutSubtreeIfNeeded()
        window.makeFirstResponder(nil)
        precondition(parking.selectedTask?.body == text, "Notes edits autosave")
        let restored = ParkingLotState(defaults: defaults)
        precondition(restored.tasks[0].title == "Follow up after this session" && restored.tasks[0].body == text,
            "Native title and notes edits persist across launches")
    }
}
