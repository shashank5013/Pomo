import Foundation
import Combine

enum Phase: String, Codable { case focus, rest }
enum TimerMode: String, Codable { case ready, running, paused, completed }

struct FocusSlice: Codable {
    let start: Date
    let end: Date
    var seconds: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

struct FocusSnapshot: Codable {
    var focusMinutes = 25
    var breakMinutes = 5
    var phase: Phase = .focus
    var mode: TimerMode = .ready
    var duration: TimeInterval = 1500
    var remaining: TimeInterval = 1500
    var deadline: Date?
    var segmentStart: Date?
    var slices: [FocusSlice] = []
    var completedFocus: [Date] = []

    var isValid: Bool {
        guard (1...180).contains(focusMinutes), (1...60).contains(breakMinutes),
              duration.isFinite, (60...10800).contains(duration),
              remaining.isFinite, (0...duration).contains(remaining),
              slices.allSatisfy({ $0.start.timeIntervalSince1970.isFinite &&
                  $0.end.timeIntervalSince1970.isFinite && $0.end >= $0.start }),
              completedFocus.allSatisfy({ $0.timeIntervalSince1970.isFinite }) else { return false }
        if mode == .running {
            guard let deadline, let segmentStart else { return false }
            return deadline.timeIntervalSince1970.isFinite && segmentStart.timeIntervalSince1970.isFinite &&
                deadline >= segmentStart && deadline.timeIntervalSince(segmentStart) <= duration + 0.01
        }
        return deadline == nil && segmentStart == nil
    }
}

@MainActor
final class FocusState: ObservableObject {
    @Published private(set) var snapshot: FocusSnapshot
    @Published private(set) var now: Date
    @Published private(set) var recoveryMessage: String?
    private let defaults: UserDefaults
    static let storageKey = "focusSnapshot.v1"

    init(defaults: UserDefaults = .standard, now: Date = Date()) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.storageKey) {
            if let saved = try? JSONDecoder().decode(FocusSnapshot.self, from: data), saved.isValid {
                snapshot = saved
            } else {
                // Keep the original data available if preferences ever become corrupt.
                defaults.set(data, forKey: "focusSnapshot.recovery")
                snapshot = FocusSnapshot()
                recoveryMessage = "Saved data couldn't be read. A recovery copy was kept."
            }
        } else {
            snapshot = FocusSnapshot()
        }
    }

    var phase: Phase { snapshot.phase }
    var mode: TimerMode { snapshot.mode }
    var isRunning: Bool { mode == .running }
    var canEdit: Bool { mode == .ready || mode == .completed }
    var remaining: TimeInterval {
        if let deadline = snapshot.deadline, isRunning {
            return min(snapshot.remaining, max(0, deadline.timeIntervalSince(now)))
        }
        return snapshot.remaining
    }
    var countdown: String {
        let seconds = Int(ceil(remaining))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
    var progress: Double { min(1, max(0, 1 - remaining / snapshot.duration)) }
    var primaryLabel: String {
        switch mode {
        case .running: return "Pause"
        case .paused: return "Resume \(phase == .focus ? "focus" : "break")"
        case .ready: return phase == .focus ? "Start focus" : "Start break"
        case .completed: return phase == .focus ? "Start break · \(snapshot.breakMinutes) min" : "Start focus · \(snapshot.focusMinutes) min"
        }
    }
    var title: String {
        if mode == .completed { return phase == .focus ? "Beautifully done." : "Ready when you are." }
        return phase == .focus ? "One thing at a time." : "A little room to breathe."
    }
    var caption: String {
        switch mode {
        case .running: return phase == .focus ? "Your time, undivided." : "Step away. Let your mind wander."
        case .paused: return "Paused. Take the time you need."
        case .completed: return phase == .focus ? "Focus saved. A little break is waiting." : "Break over. Come back refreshed."
        case .ready: return "Set your rhythm. We'll keep the time."
        }
    }

    func setMinutes(focus: Int? = nil, rest: Int? = nil) {
        guard canEdit else { return }
        if let focus { snapshot.focusMinutes = min(180, max(1, focus)) }
        if let rest { snapshot.breakMinutes = min(60, max(1, rest)) }
        if mode == .ready { resetDuration() }
        save()
    }

    func select(_ phase: Phase) {
        guard canEdit else { return }
        snapshot.phase = phase
        snapshot.mode = .ready
        resetDuration()
        save()
    }

    /// Returns true only for a newly completed phase, including a late wake or relaunch.
    @discardableResult func tick(at date: Date = Date()) -> Bool {
        now = date
        guard isRunning, let deadline = snapshot.deadline, date >= deadline else { return false }
        credit(until: deadline)
        if phase == .focus { snapshot.completedFocus.append(deadline) }
        snapshot.mode = .completed
        snapshot.remaining = 0
        snapshot.deadline = nil
        snapshot.segmentStart = nil
        save()
        return true
    }

    /// A running phase is never silently replaced. Completed phases advance on a click.
    func start(at date: Date = Date()) {
        now = date
        guard !isRunning else { return }
        if mode == .completed {
            snapshot.phase = phase == .focus ? .rest : .focus
            snapshot.mode = .ready
        }
        if mode == .ready { resetDuration() }
        snapshot.deadline = date.addingTimeInterval(snapshot.remaining)
        snapshot.segmentStart = date
        snapshot.mode = .running
        save()
    }

    func pause(at date: Date = Date()) {
        guard !tick(at: date), isRunning else { return }
        let left = remaining
        credit(until: date)
        snapshot.remaining = left
        snapshot.deadline = nil
        snapshot.segmentStart = nil
        snapshot.mode = .paused
        save()
    }

    func stop(at date: Date = Date()) {
        _ = tick(at: date)
        if isRunning { credit(until: date) }
        snapshot.mode = .ready
        snapshot.deadline = nil
        snapshot.segmentStart = nil
        resetDuration()
        save()
    }

    func focusSeconds(on day: Date? = nil, calendar: Calendar = .current) -> TimeInterval {
        var slices = snapshot.slices
        if phase == .focus, isRunning, let start = snapshot.segmentStart, let deadline = snapshot.deadline {
            slices.append(FocusSlice(start: start, end: max(start, min(now, deadline))))
        }
        guard let day else { return slices.reduce(0) { $0 + $1.seconds } }
        guard let interval = calendar.dateInterval(of: .day, for: day) else { return 0 }
        return slices.reduce(0) { sum, slice in
            sum + max(0, min(slice.end, interval.end).timeIntervalSince(max(slice.start, interval.start)))
        }
    }

    var todaySessions: Int {
        snapshot.completedFocus.filter { Calendar.current.isDate($0, inSameDayAs: now) }.count
    }

    static func durationLabel(_ seconds: TimeInterval) -> String {
        let minutes = Int(max(0, seconds) / 60)
        if minutes == 0 { return seconds > 0 ? "<1m" : "0m" }
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }

    private func resetDuration() {
        snapshot.duration = Double(phase == .focus ? snapshot.focusMinutes : snapshot.breakMinutes) * 60
        snapshot.remaining = snapshot.duration
    }

    private func credit(until date: Date) {
        guard phase == .focus, let start = snapshot.segmentStart, let deadline = snapshot.deadline else { return }
        let end = max(start, min(date, deadline))
        if end > start { snapshot.slices.append(FocusSlice(start: start, end: end)) }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(snapshot) { defaults.set(data, forKey: Self.storageKey) }
    }
}
