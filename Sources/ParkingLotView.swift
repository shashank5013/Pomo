import SwiftUI

struct ParkingLotView: View {
    @ObservedObject var state: ParkingLotState
    let accent: Color
    @State private var draft = ""
    @SwiftUI.FocusState private var isAdding: Bool

    var body: some View {
        if let task = state.selectedTask {
            TaskDetailView(state: state, task: task, accent: accent).id(task.id)
        } else {
            taskList
        }
    }

    private var taskList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("All your tasks.")
                .font(.system(size: 25, weight: .regular, design: .serif))
                .overlay(WindowDragSurface())
            Text("Park the thought. Keep your flow.")
                .font(.system(size: 11)).foregroundStyle(accent.opacity(0.8)).padding(.top, 6)
            HStack(spacing: 6) {
                TextField("Something to come back to…", text: $draft)
                    .textFieldStyle(.plain).font(.system(size: 11))
                    .focused($isAdding).onSubmit(addTask)
                    .accessibilityLabel("New parking lot task")
                    .onChange(of: draft) { _, value in
                        if value.count > ParkingLotState.titleLimit { draft = String(value.prefix(ParkingLotState.titleLimit)) }
                    }
                Button(action: addTask) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .semibold))
                        .frame(width: 25, height: 25).contentShape(Rectangle())
                }
                .buttonStyle(.plain).background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Add task").help("Add task (Return)")
            }
            .padding(.leading, 10).padding(.trailing, 4).frame(height: 34)
            .background(Color.white.opacity(0.25), in: RoundedRectangle(cornerRadius: 9))
            .padding(.top, 9)

            if state.tasks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray").font(.system(size: 24, weight: .light))
                    Text("A clear mind starts here.").font(.system(size: 11))
                }
                .foregroundStyle(accent.opacity(0.6))
                .frame(maxWidth: .infinity).frame(height: 208).padding(.top, 8)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 4) {
                        ForEach(state.orderedTasks) { task in
                            ParkingTaskRow(task: task, accent: accent,
                                complete: { state.setComplete($0, id: task.id) },
                                open: {
                                    NSApp.keyWindow?.makeFirstResponder(nil)
                                    state.openTask(id: task.id)
                                },
                                delete: { state.delete(id: task.id) })
                        }
                    }.padding(.vertical, 2)
                }
                .frame(height: 208)
                .padding(.top, 8)
            }
            HStack {
                Text("\(state.openCount) open · \(state.completedCount) completed").font(.system(size: 9))
                Spacer()
                if state.completedCount > 0 {
                    Button("Clear done") { state.clearCompleted() }
                        .buttonStyle(.plain).font(.system(size: 9, weight: .medium))
                        .help("Remove completed tasks from your parking lot")
                }
            }
            .foregroundStyle(accent.opacity(0.8)).padding(.top, 10)
            if let message = state.recoveryMessage {
                Text(message).font(.system(size: 9)).padding(.top, 8)
            }
        }
        .foregroundStyle(accent)
    }

    private func addTask() {
        if state.add(draft) { draft = ""; isAdding = true }
    }
}

struct ParkingTaskRow: View {
    let task: ParkingTask
    let accent: Color
    let complete: (Bool) -> Void
    let open: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Toggle("Complete \(task.title)", isOn: Binding(get: { task.isComplete }, set: { complete($0) }))
                .toggleStyle(.checkbox).labelsHidden().controlSize(.small).tint(accent)
                .padding(.top, 2)
            Button(action: open) {
                Text(task.title).font(.system(size: 11)).lineLimit(3)
                    .strikethrough(task.isComplete).opacity(task.isComplete ? 0.55 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).help("Open task details")
            .accessibilityLabel("Open task: \(task.title)")
            Menu {
                Button("Open task", action: open)
                Button("Delete task", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 10, weight: .semibold))
                    .frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Options for \(task.title)")
        }
        .padding(.horizontal, 8).padding(.vertical, 8)
        .background(Color.white.opacity(task.isComplete ? 0.07 : 0.19), in: RoundedRectangle(cornerRadius: 8))
    }
}
