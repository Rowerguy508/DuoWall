import SwiftUI
import SwiftData

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var cloudKitManager: CloudKitManager
    @Environment(\.modelContext) private var modelContext

    @StateObject private var mealsVM = MealsViewModel()
    @StateObject private var tasksVM = TasksViewModel()
    @StateObject private var budgetVM = BudgetViewModel()

    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    headerSection

                    // Quick Stats
                    statsSection

                    // Today's Meals Preview
                    todaysMealsSection

                    // Upcoming Tasks
                    upcomingTasksSection

                    // Savings Progress
                    savingsSection

                    // Date Night Placeholder
                    dateNightSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("DuoWall")
                        .font(.headline)
                        .foregroundStyle(AppColors.textPrimary)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
        .onAppear {
            loadData()
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(greetingText)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(AppColors.textPrimary)

            HStack {
                Image(systemName: cloudKitManager.syncStatus == .synced ? "checkmark.icloud.fill" : "arrow.triangle.2.circlepath.icloud.fill")
                    .foregroundStyle(cloudKitManager.syncStatus == .synced ? .green : .orange)
                    .font(.caption)

                Text(syncStatusText)
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 {
            return "Good morning"
        } else if hour < 17 {
            return "Good afternoon"
        } else {
            return "Good evening"
        }
    }

    private var syncStatusText: String {
        switch cloudKitManager.syncStatus {
        case .idle: return "Ready"
        case .syncing: return "Syncing..."
        case .synced: return "All synced"
        case .error(let msg): return "Sync error: \(msg)"
        }
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        HStack(spacing: 12) {
            StatCard(
                icon: "checklist",
                value: "\(tasksVM.todayTasks.count)",
                label: "Tasks Today",
                color: .blue
            )

            StatCard(
                icon: "fork.knife",
                value: "\(todaysMealCount)",
                label: "Meals Planned",
                color: .orange
            )

            StatCard(
                icon: "dollarsign.circle.fill",
                value: budgetVM.totalSavings.currencyString,
                label: "Saved",
                color: .green
            )
        }
    }

    private var todaysMealCount: Int {
        mealsVM.mealEntries.filter { Calendar.current.isDateInToday($0.date) }.count
    }

    // MARK: - Today's Meals Section

    private var todaysMealsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Today's Meals", icon: "fork.knife")

            let todaysMeals = mealsVM.mealEntries.filter { Calendar.current.isDateInToday($0.date) }

            if todaysMeals.isEmpty {
                EmptyStateCard(
                    icon: "fork.knife",
                    message: "No meals planned for today",
                    actionLabel: "Plan Meals",
                    action: {}
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(todaysMeals, id: \.id) { meal in
                        MealPreviewRow(meal: meal)
                    }
                }
            }
        }
        .padding(16)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    // MARK: - Upcoming Tasks Section

    private var upcomingTasksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Upcoming Tasks", icon: "checklist")

            let upcoming = Array(tasksVM.filteredTasks.prefix(3))

            if upcoming.isEmpty {
                EmptyStateCard(
                    icon: "checkmark.circle",
                    message: "All caught up!",
                    actionLabel: nil,
                    action: {}
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(upcoming, id: \.id) { task in
                        TaskPreviewRow(task: task)
                    }
                }
            }
        }
        .padding(16)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    // MARK: - Savings Section

    private var savingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Savings Goals", icon: "dollarsign.circle.fill")

            if budgetVM.goals.isEmpty {
                EmptyStateCard(
                    icon: "banknote",
                    message: "No savings goals yet",
                    actionLabel: "Add Goal",
                    action: {}
                )
            } else {
                let topGoals = Array(budgetVM.goalSummaries.prefix(2))
                VStack(spacing: 12) {
                    ForEach(topGoals, id: \.id) { summary in
                        GoalPreviewRow(summary: summary)
                    }
                }
            }
        }
        .padding(16)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    // MARK: - Date Night Section (Placeholder)

    private var dateNightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Date Night", icon: "heart.fill")

            VStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.largeTitle)
                    .foregroundStyle(AppColors.primary)

                Text("Resy & OpenTable Integration")
                    .font(.headline)
                    .foregroundStyle(AppColors.textPrimary)

                Text("Coming Soon!")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [AppColors.primary.opacity(0.1), AppColors.secondary.opacity(0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Data Loading

    private func loadData() {
        mealsVM.setModelContext(modelContext)
        tasksVM.setModelContext(modelContext)
        budgetVM.setModelContext(modelContext)

        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        mealsVM.loadData(coupleSpaceID: spaceID, userRecordName: userRecordName)
        tasksVM.loadTasks(coupleSpaceID: spaceID, userRecordName: userRecordName)
        budgetVM.loadData(coupleSpaceID: spaceID, userRecordName: userRecordName)
    }
}

// MARK: - Supporting Views

struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(AppColors.textPrimary)

            Text(label)
                .font(.caption)
                .foregroundStyle(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct SectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(AppColors.primary)
            Text(title)
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)
            Spacer()
        }
    }
}

struct EmptyStateCard: View {
    let icon: String
    let message: String
    let actionLabel: String?
    let action: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(AppColors.textSecondary.opacity(0.5))

            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)

            if let label = actionLabel {
                Button(action: action) {
                    Text(label)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(AppColors.primary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

struct MealPreviewRow: View {
    let meal: MealEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: meal.mealType.icon)
                .foregroundStyle(.orange)
                .frame(width: 32, height: 32)
                .background(Color.orange.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(meal.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(AppColors.textPrimary)

                Text(meal.mealType.displayName)
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            Spacer()

            if meal.visibility == .privateVisible {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .padding(12)
        .background(AppColors.background)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct TaskPreviewRow: View {
    let task: TaskItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(task.isComplete ? .green : AppColors.textSecondary)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(task.isComplete ? AppColors.textSecondary : AppColors.textPrimary)
                    .strikethrough(task.isComplete)

                if let dueDate = task.dueDate {
                    Text(dueDate.relativeString)
                        .font(.caption)
                        .foregroundStyle(dueDate < Date() && !task.isComplete ? .red : AppColors.textSecondary)
                }
            }

            Spacer()

            Image(systemName: task.assignee.icon)
                .font(.caption)
                .foregroundStyle(AppColors.textSecondary)
        }
        .padding(12)
        .background(AppColors.background)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct GoalPreviewRow: View {
    let summary: GoalSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(summary.goal.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(AppColors.textPrimary)

                Spacer()

                Text("\(summary.currentAmount.currencyString) / \(summary.goal.targetAmount.currencyString)")
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(AppColors.background)
                        .frame(height: 8)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(AppColors.gradientPrimary)
                        .frame(width: geo.size.width * summary.progress, height: 8)
                }
            }
            .frame(height: 8)
        }
        .padding(12)
        .background(AppColors.background)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    HomeView()
        .environmentObject(AppState())
        .environmentObject(CloudKitManager.shared)
}
