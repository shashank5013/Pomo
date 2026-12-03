import Foundation
import Combine

struct ParkingTask: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var body: String
    var isComplete: Bool
    let createdAt: Date

    private enum CodingKeys: String, CodingKey { case id, title, body, isComplete, createdAt }

    init(id: UUID, title: String, body: String = "", isComplete: Bool, createdAt: Date) {
        self.id = id
        self.title = title
        self.body = body
        self.isComplete = isComplete
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        // Existing tasks predate notes; keep their identity and completion state intact.
        body = try values.decodeIfPresent(String.self, forKey: .body) ?? ""
        isComplete = try values.decode(Bool.self, forKey: .isComplete)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
    }
}

@MainActor
final class ParkingLotState: ObservableObject {
    static let storageKey = "parkingLot.tasks.v1"
    static let titleLimit = 500
    static let bodyLimit = 20_000
    @Published private(set) var tasks: [ParkingTask] = []
    @Published private(set) var recoveryMessage: String?
    @Published var isShowing = false
    @Published private(set) var selectedTaskID: UUID?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.storageKey) else { return }
        guard let saved = try? JSONDecoder().decode([ParkingTask].self, from: data),
              Set(saved.map(\.id)).count == saved.count,
              saved.allSatisfy({ !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                  $0.title.count <= Self.titleLimit && $0.body.count <= Self.bodyLimit &&
                  $0.createdAt.timeIntervalSince1970.isFinite }) else {
            defaults.set(data, forKey: "parkingLot.tasks.recovery")
            recoveryMessage = "Couldn't read your tasks. A recovery copy was kept."
            return
        }
        tasks = saved
    }

    var openCount: Int { tasks.filter { !$0.isComplete }.count }
    var completedCount: Int { tasks.count - openCount }
    var orderedTasks: [ParkingTask] {
        tasks.filter { !$0.isComplete } + tasks.filter(\.isComplete)
    }
    var selectedTask: ParkingTask? { tasks.first { $0.id == selectedTaskID } }

    func openTask(id: UUID) {
        guard tasks.contains(where: { $0.id == id }) else { return }
        selectedTaskID = id
        isShowing = true
    }

    func showTaskList() { selectedTaskID = nil }

    @discardableResult func add(_ title: String, at date: Date = Date()) -> Bool {
        let title = Self.clean(title)
        guard !title.isEmpty else { return false }
        tasks.append(ParkingTask(id: UUID(), title: title, isComplete: false, createdAt: date))
        save()
        return true
    }

    func setComplete(_ complete: Bool, id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }), tasks[index].isComplete != complete else { return }
        tasks[index].isComplete = complete
        save()
    }

    @discardableResult func rename(id: UUID, title: String) -> Bool {
        let title = Self.clean(title)
        guard !title.isEmpty, let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        if tasks[index].title != title {
            tasks[index].title = title
            save()
        }
        return true
    }

    func delete(id: UUID) {
        tasks.removeAll { $0.id == id }
        if selectedTaskID == id { showTaskList() }
        save()
    }

    func clearCompleted() {
        tasks.removeAll(where: \.isComplete)
        if selectedTaskID != nil && selectedTask == nil { showTaskList() }
        save()
    }

    func setBody(id: UUID, body: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let body = String(body.prefix(Self.bodyLimit))
        guard tasks[index].body != body else { return }
        tasks[index].body = body
        save()
    }

    private static func clean(_ title: String) -> String {
        String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(titleLimit))
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tasks) { defaults.set(data, forKey: Self.storageKey) }
    }
}
