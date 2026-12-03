import SwiftUI

enum PomoPalette {
    static let ink = Color(red: 0.28, green: 0.18, blue: 0.15)
    static let parkingAccent = Color(red: 0.32, green: 0.25, blue: 0.47)
    static let parkingTint = Color(red: 0.80, green: 0.75, blue: 0.94)
    static func accent(_ phase: Phase) -> Color {
        phase == .focus ? Color(red: 0.49, green: 0.26, blue: 0.20) : Color(red: 0.12, green: 0.38, blue: 0.29)
    }
    static func tint(_ phase: Phase) -> Color {
        phase == .focus ? Color(red: 1, green: 0.77, blue: 0.65) : Color(red: 0.63, green: 0.87, blue: 0.75)
    }
}

struct TimerView: View {
    @ObservedObject var state: FocusState
    @ObservedObject var parkingLot: ParkingLotState
    let primary: () -> Void
    let stop: () -> Void
    let hide: () -> Void
    let quit: () -> Void
    var forceOpaque = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var accent: Color {
        parkingLot.isShowing ? PomoPalette.parkingAccent : PomoPalette.accent(state.phase)
    }
    private var tint: Color {
        parkingLot.isShowing ? PomoPalette.parkingTint : PomoPalette.tint(state.phase)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                HStack(spacing: 7) {
                    Image(systemName: "circle.lefthalf.filled").font(.system(size: 14))
                    Text("pomo").font(.system(size: 17, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("A LITTLE FOCUS").font(.system(size: 8, weight: .semibold)).tracking(1.5)
                }
                .overlay(WindowDragSurface())
                Button(action: hide) {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
                        .frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Hide timer window")
                .help("Hide window. Your timer keeps running.")
            }
            .foregroundStyle(accent)

            HStack(spacing: 4) {
                phaseButton("Focus", phase: .focus, symbol: "sun.max")
                phaseButton("Break", phase: .rest, symbol: "leaf")
                Button {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    parkingLot.showTaskList()
                    parkingLot.isShowing = true
                } label: {
                    HStack(spacing: 5) {
                        Label("Parking lot", systemImage: "tray")
                        if parkingLot.openCount > 0 {
                            Text("\(parkingLot.openCount)").font(.system(size: 8, weight: .semibold))
                        }
                    }
                    .font(.system(size: 10, weight: .medium))
                    .padding(.horizontal, 10).padding(.vertical, 6).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background(parkingLot.isShowing ? accent.opacity(0.12) : Color.clear, in: Capsule())
                .accessibilityLabel("Parking lot tab")
                .accessibilityAddTraits(parkingLot.isShowing ? .isSelected : [])
            }
            .foregroundStyle(accent).padding(.top, 20)

            if parkingLot.isShowing {
                ParkingLotView(state: parkingLot, accent: accent).padding(.top, 18)
                Rectangle().fill(accent.opacity(0.16)).frame(height: 1).padding(.top, 15).padding(.bottom, 12)
                HStack {
                    Label(timerStatus, systemImage: state.phase == .focus ? "sun.max" : "leaf")
                        .font(.system(size: 10)).monospacedDigit()
                    Spacer()
                    Button("Back to timer") {
                        NSApp.keyWindow?.makeFirstResponder(nil)
                        parkingLot.isShowing = false
                    }.buttonStyle(.plain).font(.system(size: 10, weight: .medium))
                }.foregroundStyle(accent)
            } else {
                timerContent
            }
            if let message = state.recoveryMessage {
                Text(message).font(.system(size: 9)).padding(.top, 8)
            }
        }
        .foregroundStyle(parkingLot.isShowing ? PomoPalette.parkingAccent : PomoPalette.ink)
        .padding(20)
        .frame(width: 336)
        .background {
            ZStack {
                if reduceTransparency || forceOpaque {
                    Color(red: 1, green: 0.97, blue: 0.94)
                } else { FrostedBackdrop() }
                LinearGradient(colors: [tint.opacity(0.85), tint.opacity(0.58)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            }.allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(accent.opacity(0.22)))
        .environment(\.colorScheme, .light)
    }

    private var timerStatus: String {
        let phase = state.phase == .focus ? "Focus" : "Break"
        switch state.mode {
        case .running: return "\(phase) · \(state.countdown)"
        case .paused: return "Paused · \(state.countdown)"
        case .ready: return "\(phase) ready"
        case .completed: return "\(phase) complete"
        }
    }

    private var timerContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(state.title)
                .font(.system(size: 25, weight: .regular, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 15)
                .overlay(WindowDragSurface())

            HStack(alignment: .center) {
                Text(state.countdown)
                    .font(.system(size: 54, weight: .light, design: .rounded))
                    .monospacedDigit().tracking(-2)
                    .accessibilityLabel("\(state.phase == .focus ? "Focus" : "Break"), \(Int(ceil(state.remaining))) seconds remaining")
                Spacer()
                ZStack {
                    Circle().stroke(accent.opacity(0.13), lineWidth: 3)
                    Circle().trim(from: 0, to: state.progress)
                        .stroke(accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: state.phase == .focus ? "sun.max" : "leaf")
                        .font(.system(size: 17, weight: .light))
                }
                .frame(width: 43, height: 43).foregroundStyle(accent).accessibilityHidden(true)
            }
            .padding(.top, 5).overlay(WindowDragSurface())

            Text(state.caption).font(.system(size: 11)).foregroundStyle(accent.opacity(0.85))
                .padding(.top, 1)

            HStack(spacing: 10) {
                minuteField("Focus", value: Binding(get: { state.snapshot.focusMinutes },
                    set: { state.setMinutes(focus: $0) }), range: 1...180)
                minuteField("Break", value: Binding(get: { state.snapshot.breakMinutes },
                    set: { state.setMinutes(rest: $0) }), range: 1...60)
            }
            .disabled(!state.canEdit).opacity(state.canEdit ? 1 : 0.65)
            .padding(.top, 18)

            HStack(spacing: 8) {
                Button(action: primary) {
                    HStack(spacing: 7) {
                        Image(systemName: state.isRunning ? "pause.fill" : "play.fill").font(.system(size: 10))
                        Text(state.primaryLabel).font(.system(size: 12, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity).frame(height: 37).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.white.opacity(0.96))
                .background(accent, in: RoundedRectangle(cornerRadius: 10))
                .keyboardShortcut(.return, modifiers: [.command])
                if state.mode == .running || state.mode == .paused {
                    Button(action: stop) {
                        Image(systemName: "stop.fill").font(.system(size: 10))
                            .frame(width: 37, height: 37).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityLabel("End session and save elapsed focus time")
                    .help("End session. Elapsed focus time is saved.")
                }
            }
            .padding(.top, 13)

            Rectangle().fill(accent.opacity(0.16)).frame(height: 1).padding(.top, 18).padding(.bottom, 13)
            HStack(alignment: .top) {
                stat("FOCUS TODAY", value: FocusState.durationLabel(state.focusSeconds(on: state.now)))
                Spacer()
                stat("ALL TIME", value: FocusState.durationLabel(state.focusSeconds()))
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    Text("\(state.todaySessions) \(state.todaySessions == 1 ? "session" : "sessions") today")
                        .font(.system(size: 9))
                    Button("Quit Pomo", action: quit).buttonStyle(.plain).font(.system(size: 9))
                        .help("Quit. A running timer resumes when Pomo reopens.")
                }.foregroundStyle(accent.opacity(0.8))
            }
        }
    }

    private func phaseButton(_ title: String, phase: Phase, symbol: String) -> some View {
        Button {
            NSApp.keyWindow?.makeFirstResponder(nil)
            parkingLot.isShowing = false
            if state.phase != phase { state.select(phase) }
        } label: {
            Label(title, systemImage: symbol).font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 10).padding(.vertical, 6).contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background(!parkingLot.isShowing && state.phase == phase ? accent.opacity(0.12) : Color.clear, in: Capsule())
        .disabled(!state.canEdit && state.phase != phase)
        .accessibilityAddTraits(!parkingLot.isShowing && state.phase == phase ? .isSelected : [])
    }

    private func minuteField(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 5) {
            Text(title).font(.system(size: 10))
            Spacer(minLength: 0)
            TextField(title + " minutes", value: value, format: .number.grouping(.never))
                .font(.system(size: 12, weight: .medium)).monospacedDigit()
                .multilineTextAlignment(.trailing).textFieldStyle(.plain).frame(width: 27)
                .accessibilityLabel(title + " duration in minutes")
            Text("m").font(.system(size: 10)).opacity(0.6)
            Stepper(title + " minutes", value: value, in: range).labelsHidden().controlSize(.mini)
        }
        .padding(.horizontal, 9).frame(height: 32)
        .background(accent.opacity(0.065), in: RoundedRectangle(cornerRadius: 8))
    }

    private func stat(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 7, weight: .semibold)).tracking(1).foregroundStyle(accent.opacity(0.8))
            Text(value).font(.system(size: 18, weight: .medium, design: .rounded)).monospacedDigit()
        }
    }
}

struct FrostedBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
