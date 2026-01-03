import SwiftUI
import SwiftData

struct TasksView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext

    @StateObject private var viewModel = TasksViewModel()

    @State private var showAddTask = false
    @State private var selectedTask: TaskItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter bar
                filterBar

                // Task list
                if viewModel.filteredTasks.isEmpty {
                    emptyState
                } else {
                    taskList
                }
            }
            .background(AppColors.background)
            .navigationTitle("Tasks")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddTask = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(AppColors.primary)
                    }
                }

                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            viewModel.showCompleted.toggle()
                        } label: {
                            Label(
                                viewModel.showCompleted ? "Hide Completed" : "Show Completed",
                                systemImage: viewModel.showCompleted ? "eye.slash" : "eye"
                            )
                        }

                        if !viewModel.completedTasks.isEmpty {
                            Button(role: .destructive) {
                                viewModel.deleteCompleted()
                            } label: {
                                Label("Delete Completed", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }
            .sheet(isPresented: $showAddTask) {
                AddTaskView(viewModel: viewModel)
            }
            .sheet(item: $selectedTask) { task in
                TaskDetailView(task: task, viewModel: viewModel)
            }
        }
        .onAppear {
            loadData()
        }
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "All",
                    isSelected: viewModel.filterAssignee == nil
                ) {
                    viewModel.filterAssignee = nil
                }

                ForEach(TaskAssignee.allCases, id: \.self) { assignee in
                    FilterChip(
                        title: assignee.displayName,
                        isSelected: viewModel.filterAssignee == assignee
                    ) {
                        viewModel.filterAssignee = assignee
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(AppColors.cardBackground)
    }

    // MARK: - Task List

    private var taskList: some View {
        List {
            // Overdue section
            if !viewModel.overdueTasks.isEmpty {
                Section {
                    ForEach(viewModel.overdueTasks, id: \.id) { task in
                        TaskRow(task: task, viewModel: viewModel) {
                            selectedTask = task
                        }
                    }
                } header: {
                    Label("Overdue", systemImage: "exclamationmark.circle.fill")
                        .foregroundStyle(.red)
                }
            }

            // Today section
            if !viewModel.todayTasks.isEmpty {
                Section {
                    ForEach(viewModel.todayTasks, id: \.id) { task in
                        TaskRow(task: task, viewModel: viewModel) {
                            selectedTask = task
                        }
                    }
                } header: {
                    Label("Today", systemImage: "sun.max.fill")
                        .foregroundStyle(.orange)
                }
            }

            // Upcoming section
            if !viewModel.upcomingTasks.isEmpty {
                Section {
                    ForEach(viewModel.upcomingTasks, id: \.id) { task in
                        TaskRow(task: task, viewModel: viewModel) {
                            selectedTask = task
                        }
                    }
                } header: {
                    Label("Upcoming", systemImage: "calendar")
                }
            }

            // No due date section
            if !viewModel.noDueDateTasks.isEmpty {
                Section {
                    ForEach(viewModel.noDueDateTasks, id: \.id) { task in
                        TaskRow(task: task, viewModel: viewModel) {
                            selectedTask = task
                        }
                    }
                } header: {
                    Text("No Due Date")
                }
            }

            // Completed section
            if viewModel.showCompleted && !viewModel.completedTasks.isEmpty {
                Section {
                    ForEach(viewModel.completedTasks, id: \.id) { task in
                        TaskRow(task: task, viewModel: viewModel) {
                            selectedTask = task
                        }
                    }
                } header: {
                    Label("Completed", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 60))
                .foregroundStyle(AppColors.success)

            Text("All caught up!")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(AppColors.textPrimary)

            Text("You have no pending tasks")
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)

            Button {
                showAddTask = true
            } label: {
                Label("Add Task", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(AppColors.primary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Data Loading

    private func loadData() {
        viewModel.setModelContext(modelContext)

        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        viewModel.loadTasks(coupleSpaceID: spaceID, userRecordName: userRecordName)
    }
}

// MARK: - Task Row

struct TaskRow: View {
    let task: TaskItem
    @ObservedObject var viewModel: TasksViewModel
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Checkbox
            Button {
                withAnimation(.spring(response: 0.3)) {
                    viewModel.toggleTask(task)
                }
            } label: {
                Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(task.isComplete ? .green : AppColors.textSecondary)
            }
            .buttonStyle(.plain)

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundStyle(task.isComplete ? AppColors.textSecondary : AppColors.textPrimary)
                    .strikethrough(task.isComplete)

                HStack(spacing: 8) {
                    if let dueDate = task.dueDate {
                        Label(dueDate.relativeString, systemImage: "calendar")
                            .font(.caption)
                            .foregroundStyle(
                                dueDate < Date() && !task.isComplete ? .red : AppColors.textSecondary
                            )
                    }

                    if task.recurrenceRule != .none {
                        Label(task.recurrenceRule.displayName, systemImage: "repeat")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }

            Spacer()

            // Assignee & visibility
            VStack(alignment: .trailing, spacing: 4) {
                Image(systemName: task.assignee.icon)
                    .font(.caption)
                    .foregroundStyle(assigneeColor)

                if task.visibility == .privateVisible {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                viewModel.deleteTask(task)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var assigneeColor: Color {
        switch task.assignee {
        case .me: return .blue
        case .partner: return AppColors.primary
        case .both: return .purple
        }
    }
}

// MARK: - Add Task View

struct AddTaskView: View {
    @ObservedObject var viewModel: TasksViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var assignee: TaskAssignee = .both
    @State private var recurrence: RecurrenceRule = .none
    @State private var customDays = 7
    @State private var visibility: Visibility = .publicVisible

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task Name", text: $title)

                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Toggle("Due Date", isOn: $hasDueDate)

                    if hasDueDate {
                        DatePicker("Date", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                    }
                }

                Section {
                    Picker("Assign To", selection: $assignee) {
                        ForEach(TaskAssignee.allCases, id: \.self) { assignee in
                            Label(assignee.displayName, systemImage: assignee.icon)
                                .tag(assignee)
                        }
                    }

                    Picker("Repeat", selection: $recurrence) {
                        ForEach(RecurrenceRule.allCases, id: \.self) { rule in
                            Text(rule.displayName).tag(rule)
                        }
                    }

                    if recurrence == .custom {
                        Stepper("Every \(customDays) days", value: $customDays, in: 1...365)
                    }
                }

                Section {
                    Picker("Visibility", selection: $visibility) {
                        ForEach(Visibility.allCases, id: \.self) { vis in
                            Label(vis.displayName, systemImage: vis.icon)
                                .tag(vis)
                        }
                    }
                }
            }
            .navigationTitle("Add Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveTask()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }

    private func saveTask() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        let task = TaskItem(
            title: title,
            notes: notes,
            dueDate: hasDueDate ? dueDate : nil,
            recurrenceRule: recurrence,
            customRecurrenceDays: recurrence == .custom ? customDays : nil,
            assignee: assignee,
            visibility: visibility,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addTask(task)
        dismiss()
    }
}

// MARK: - Task Detail View

struct TaskDetailView: View {
    let task: TaskItem
    @ObservedObject var viewModel: TasksViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Status card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                                .font(.title)
                                .foregroundStyle(task.isComplete ? .green : AppColors.textSecondary)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(task.title)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(AppColors.textPrimary)

                                Text(task.isComplete ? "Completed" : "Pending")
                                    .font(.subheadline)
                                    .foregroundStyle(task.isComplete ? .green : AppColors.textSecondary)
                            }
                        }

                        Divider()

                        // Details
                        VStack(spacing: 12) {
                            if let dueDate = task.dueDate {
                                DetailRow(
                                    icon: "calendar",
                                    label: "Due Date",
                                    value: dueDate.formatted(date: .abbreviated, time: .shortened)
                                )
                            }

                            DetailRow(
                                icon: task.assignee.icon,
                                label: "Assigned To",
                                value: task.assignee.displayName
                            )

                            if task.recurrenceRule != .none {
                                DetailRow(
                                    icon: "repeat",
                                    label: "Repeats",
                                    value: task.recurrenceRule.displayName
                                )
                            }

                            DetailRow(
                                icon: task.visibility.icon,
                                label: "Visibility",
                                value: task.visibility.displayName
                            )
                        }
                    }
                    .padding()
                    .background(AppColors.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Notes
                    if !task.notes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes")
                                .font(.headline)
                                .foregroundStyle(AppColors.textPrimary)

                            Text(task.notes)
                                .font(.body)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Action buttons
                    VStack(spacing: 12) {
                        Button {
                            withAnimation {
                                viewModel.toggleTask(task)
                            }
                        } label: {
                            HStack {
                                Image(systemName: task.isComplete ? "arrow.uturn.backward" : "checkmark")
                                Text(task.isComplete ? "Mark Incomplete" : "Mark Complete")
                            }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(task.isComplete ? Color.orange : AppColors.success)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        Button {
                            showDeleteAlert = true
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("Delete Task")
                            }
                            .font(.headline)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.red.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding()
            }
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .alert("Delete Task?", isPresented: $showDeleteAlert) {
                Button("Delete", role: .destructive) {
                    viewModel.deleteTask(task)
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This action cannot be undone.")
            }
        }
    }
}

struct DetailRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(AppColors.primary)
                .frame(width: 24)

            Text(label)
                .foregroundStyle(AppColors.textSecondary)

            Spacer()

            Text(value)
                .foregroundStyle(AppColors.textPrimary)
        }
        .font(.subheadline)
    }
}

#Preview {
    TasksView()
        .environmentObject(AppState())
}
