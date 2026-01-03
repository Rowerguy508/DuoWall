import Foundation
import SwiftData
import CloudKit

@MainActor
final class TasksViewModel: ObservableObject {
    @Published var tasks: [TaskItem] = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var filterAssignee: TaskAssignee?
    @Published var showCompleted = false

    private var modelContext: ModelContext?
    private let cloudKitManager = CloudKitManager.shared

    var filteredTasks: [TaskItem] {
        var result = tasks

        if !showCompleted {
            result = result.filter { !$0.isComplete }
        }

        if let assignee = filterAssignee {
            result = result.filter { $0.assignee == assignee }
        }

        return result.sorted { task1, task2 in
            // Sort by: incomplete first, then by due date (earliest first), then by created date
            if task1.isComplete != task2.isComplete {
                return !task1.isComplete
            }

            if let date1 = task1.dueDate, let date2 = task2.dueDate {
                return date1 < date2
            } else if task1.dueDate != nil {
                return true
            } else if task2.dueDate != nil {
                return false
            }

            return task1.createdAt > task2.createdAt
        }
    }

    var overdueTasks: [TaskItem] {
        filteredTasks.filter { task in
            guard let dueDate = task.dueDate, !task.isComplete else { return false }
            return dueDate < Date()
        }
    }

    var todayTasks: [TaskItem] {
        filteredTasks.filter { task in
            guard let dueDate = task.dueDate, !task.isComplete else { return false }
            return Calendar.current.isDateInToday(dueDate)
        }
    }

    var upcomingTasks: [TaskItem] {
        filteredTasks.filter { task in
            guard let dueDate = task.dueDate, !task.isComplete else { return false }
            return dueDate > Date() && !Calendar.current.isDateInToday(dueDate)
        }
    }

    var noDueDateTasks: [TaskItem] {
        filteredTasks.filter { $0.dueDate == nil && !$0.isComplete }
    }

    var completedTasks: [TaskItem] {
        filteredTasks.filter { $0.isComplete }
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func loadTasks(coupleSpaceID: String, userRecordName: String) {
        guard let context = modelContext else { return }

        let predicate = #Predicate<TaskItem> { task in
            task.coupleSpaceID == coupleSpaceID &&
            (task.visibilityRaw == "public" || task.ownerUserRecordName == userRecordName)
        }

        let descriptor = FetchDescriptor<TaskItem>(predicate: predicate, sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        tasks = (try? context.fetch(descriptor)) ?? []
    }

    func addTask(_ task: TaskItem) {
        guard let context = modelContext else { return }

        context.insert(task)
        try? context.save()
        tasks.append(task)

        Task {
            _ = try? await cloudKitManager.save(record: task.toCKRecord())
        }
    }

    func updateTask(_ task: TaskItem) {
        guard let context = modelContext else { return }

        task.updatedAt = Date()
        try? context.save()

        if let index = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[index] = task
        }

        Task {
            _ = try? await cloudKitManager.save(record: task.toCKRecord())
        }
    }

    func toggleTask(_ task: TaskItem) {
        guard let context = modelContext else { return }

        task.isComplete.toggle()
        task.updatedAt = Date()

        // Handle recurring tasks
        if task.isComplete, let newTask = RecurrenceCalculator.completeRecurringTask(task) {
            context.insert(newTask)
            tasks.append(newTask)
        }

        try? context.save()

        if let index = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[index] = task
        }

        Task {
            _ = try? await cloudKitManager.save(record: task.toCKRecord())
        }
    }

    func deleteTask(_ task: TaskItem) {
        guard let context = modelContext else { return }

        tasks.removeAll { $0.id == task.id }
        context.delete(task)
        try? context.save()

        if let recordID = task.cloudKitRecordID {
            Task {
                try? await cloudKitManager.delete(recordID: CKRecord.ID(recordName: recordID))
            }
        }
    }

    func deleteCompleted() {
        guard let context = modelContext else { return }

        let completed = tasks.filter { $0.isComplete }
        for task in completed {
            tasks.removeAll { $0.id == task.id }
            context.delete(task)
        }

        try? context.save()
    }
}
