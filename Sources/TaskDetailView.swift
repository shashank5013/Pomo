import SwiftUI

struct TaskDetailView: View {
    @ObservedObject var state: ParkingLotState
    let task: ParkingTask
    let accent: Color
    @State private var title: String

    init(state: ParkingLotState, task: ParkingTask, accent: Color) {
        self.state = state
        self.task = task
        self.accent = accent
        _title = State(initialValue: task.title)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    state.showTaskList()
                } label: {
                    Label("All tasks", systemImage: "chevron.left")
                        .font(.system(size: 11, weight: .medium))
                        .frame(height: 26).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Back to all tasks")
                Spacer()
                Toggle("Done", isOn: Binding(get: { task.isComplete },
                    set: { state.setComplete($0, id: task.id) }))
                    .toggleStyle(.checkbox).controlSize(.small).font(.system(size: 11)).tint(accent)
            }

            Text("TITLE").font(.system(size: 8, weight: .semibold)).tracking(1.2)
                .foregroundStyle(accent.opacity(0.7)).padding(.top, 16)
            TextField("Task title", text: $title)
                .font(.system(size: 22, weight: .regular, design: .serif)).textFieldStyle(.plain)
                .padding(.top, 7)
                .accessibilityLabel("Task title")
                .onChange(of: title) { _, value in
                    let bounded = String(value.prefix(ParkingLotState.titleLimit))
                    if bounded != value { title = bounded }
                    _ = state.rename(id: task.id, title: bounded)
                }

            Text("NOTES").font(.system(size: 8, weight: .semibold)).tracking(1.2)
                .foregroundStyle(accent.opacity(0.7)).padding(.top, 20).padding(.bottom, 9)
            ZStack(alignment: .topLeading) {
                if task.body.isEmpty {
                    Text("Ideas, context, next steps…")
                        .font(.system(size: 12)).foregroundStyle(accent.opacity(0.45))
                        .padding(.horizontal, 14).padding(.top, 14).allowsHitTesting(false)
                }
                TextEditor(text: Binding(get: { task.body }, set: { state.setBody(id: task.id, body: $0) }))
                    .font(.system(size: 12)).lineSpacing(4).scrollContentBackground(.hidden)
                    .padding(9).frame(height: 208)
                    .accessibilityLabel("Task notes")
            }
            .background(Color.white.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(accent.opacity(0.1)))

            HStack {
                Label(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Add a title to save it." : "Saved automatically",
                    systemImage: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "pencil" : "checkmark.circle")
                    .font(.system(size: 9))
                Spacer()
                Text("\(task.body.count)/\(ParkingLotState.bodyLimit)")
                    .font(.system(size: 9)).monospacedDigit()
            }
            .foregroundStyle(accent.opacity(0.65)).padding(.top, 10)
        }
        .foregroundStyle(accent)
    }
}
