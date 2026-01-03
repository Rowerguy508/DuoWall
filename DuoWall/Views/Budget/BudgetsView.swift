import SwiftUI
import SwiftData
import Charts

struct BudgetsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext

    @StateObject private var viewModel = BudgetViewModel()

    @State private var showAddGoal = false
    @State private var selectedGoal: BudgetGoal?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Summary card
                    summaryCard

                    // Goals list
                    goalsSection

                    // Recent transactions
                    recentTransactionsSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(AppColors.background)
            .navigationTitle("Budget")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddGoal = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(AppColors.primary)
                    }
                }
            }
            .sheet(isPresented: $showAddGoal) {
                AddGoalView(viewModel: viewModel)
            }
            .sheet(item: $selectedGoal) { goal in
                GoalDetailView(goal: goal, viewModel: viewModel)
            }
        }
        .onAppear {
            loadData()
        }
    }

    // MARK: - Summary Card

    private var summaryCard: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Saved")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)

                    Text(viewModel.totalSavings.currencyString)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(AppColors.textPrimary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("Target")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)

                    Text(viewModel.totalTargets.currencyString)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }

            // Progress bar
            GeometryReader { geo in
                let progress = viewModel.totalTargets > 0
                    ? min(1, viewModel.totalSavings / viewModel.totalTargets)
                    : 0

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(AppColors.background)
                        .frame(height: 12)

                    RoundedRectangle(cornerRadius: 6)
                        .fill(AppColors.gradientPrimary)
                        .frame(width: geo.size.width * progress, height: 12)
                }
            }
            .frame(height: 12)

            Text("\(Int((viewModel.totalSavings / max(1, viewModel.totalTargets)) * 100))% of goal")
                .font(.caption)
                .foregroundStyle(AppColors.textSecondary)
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    // MARK: - Goals Section

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Savings Goals")
                    .font(.headline)
                    .foregroundStyle(AppColors.textPrimary)

                Spacer()

                Text("\(viewModel.goals.count) goals")
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            if viewModel.goalSummaries.isEmpty {
                emptyGoalsState
            } else {
                VStack(spacing: 12) {
                    ForEach(viewModel.goalSummaries, id: \.id) { summary in
                        GoalCard(summary: summary) {
                            selectedGoal = summary.goal
                        }
                    }
                }
            }
        }
    }

    private var emptyGoalsState: some View {
        VStack(spacing: 16) {
            Image(systemName: "target")
                .font(.system(size: 40))
                .foregroundStyle(AppColors.textSecondary.opacity(0.5))

            Text("No savings goals yet")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            Text("Create a goal to start tracking your savings")
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)

            Button {
                showAddGoal = true
            } label: {
                Label("Add Goal", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(AppColors.primary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Recent Transactions

    private var recentTransactionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Activity")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            if viewModel.recentTransactions.isEmpty {
                Text("No transactions yet")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(AppColors.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.recentTransactions, id: \.id) { transaction in
                        TransactionRow(transaction: transaction, goals: viewModel.goals)
                    }
                }
                .padding()
                .background(AppColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    // MARK: - Data Loading

    private func loadData() {
        viewModel.setModelContext(modelContext)

        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        viewModel.loadData(coupleSpaceID: spaceID, userRecordName: userRecordName)
    }
}

// MARK: - Goal Card

struct GoalCard: View {
    let summary: GoalSummary
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(summary.goal.title)
                            .font(.headline)
                            .foregroundStyle(AppColors.textPrimary)

                        if let targetDate = summary.goal.targetDate {
                            Text("Target: \(targetDate.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Text(summary.currentAmount.currencyString)
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundStyle(AppColors.primary)

                        Text("of \(summary.goal.targetAmount.currencyString)")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }

                // Progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(AppColors.background)
                            .frame(height: 8)

                        RoundedRectangle(cornerRadius: 4)
                            .fill(progressColor)
                            .frame(width: geo.size.width * summary.progress, height: 8)
                    }
                }
                .frame(height: 8)

                HStack {
                    Text("\(Int(summary.progress * 100))%")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(progressColor)

                    Spacer()

                    if summary.goal.visibility == .privateVisible {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }
            .padding()
            .background(AppColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
    }

    private var progressColor: Color {
        if summary.progress >= 1 {
            return .green
        } else if summary.progress >= 0.5 {
            return AppColors.primary
        } else {
            return .orange
        }
    }
}

// MARK: - Transaction Row

struct TransactionRow: View {
    let transaction: BudgetTransaction
    let goals: [BudgetGoal]

    private var goalTitle: String {
        goals.first { $0.id == transaction.goalID }?.title ?? "Unknown Goal"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: transaction.transactionType.icon)
                .foregroundStyle(transaction.transactionType == .contribution ? .green : .red)
                .frame(width: 32, height: 32)
                .background(
                    (transaction.transactionType == .contribution ? Color.green : Color.red)
                        .opacity(0.15)
                )
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(goalTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(AppColors.textPrimary)

                Text(transaction.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            Spacer()

            Text("\(transaction.transactionType == .contribution ? "+" : "-")\(transaction.amount.currencyString)")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(transaction.transactionType == .contribution ? .green : .red)
        }
    }
}

// MARK: - Add Goal View

struct AddGoalView: View {
    @ObservedObject var viewModel: BudgetViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var targetAmount = ""
    @State private var hasTargetDate = false
    @State private var targetDate = Date().addingTimeInterval(30 * 24 * 60 * 60) // 30 days
    @State private var notes = ""
    @State private var visibility: Visibility = .publicVisible

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Goal Name (e.g., Trip to Madrid)", text: $title)

                    HStack {
                        Text("$")
                        TextField("Target Amount", text: $targetAmount)
                            .keyboardType(.decimalPad)
                    }
                }

                Section {
                    Toggle("Target Date", isOn: $hasTargetDate)

                    if hasTargetDate {
                        DatePicker("Date", selection: $targetDate, displayedComponents: .date)
                    }
                }

                Section {
                    Picker("Visibility", selection: $visibility) {
                        ForEach(Visibility.allCases, id: \.self) { vis in
                            Label(vis.displayName, systemImage: vis.icon)
                                .tag(vis)
                        }
                    }

                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("New Savings Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveGoal()
                    }
                    .disabled(title.isEmpty || targetAmount.isEmpty)
                }
            }
        }
    }

    private func saveGoal() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName,
              let amount = Double(targetAmount) else { return }

        let goal = BudgetGoal(
            title: title,
            notes: notes,
            targetAmount: amount,
            targetDate: hasTargetDate ? targetDate : nil,
            visibility: visibility,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addGoal(goal)
        dismiss()
    }
}

// MARK: - Goal Detail View

struct GoalDetailView: View {
    let goal: BudgetGoal
    @ObservedObject var viewModel: BudgetViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showAddTransaction = false
    @State private var showDeleteAlert = false

    private var summary: GoalSummary? {
        viewModel.goalSummaries.first { $0.goal.id == goal.id }
    }

    private var transactions: [BudgetTransaction] {
        viewModel.transactionsForGoal(goal)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Summary card
                    if let summary = summary {
                        summarySection(summary)
                    }

                    // Chart
                    chartSection

                    // Transactions
                    transactionsSection
                }
                .padding()
            }
            .background(AppColors.background)
            .navigationTitle(goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showAddTransaction = true
                        } label: {
                            Label("Add Transaction", systemImage: "plus")
                        }

                        Button(role: .destructive) {
                            showDeleteAlert = true
                        } label: {
                            Label("Delete Goal", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showAddTransaction) {
                AddTransactionView(goalID: goal.id, viewModel: viewModel)
            }
            .alert("Delete Goal?", isPresented: $showDeleteAlert) {
                Button("Delete", role: .destructive) {
                    viewModel.deleteGoal(goal)
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will also delete all transactions. This action cannot be undone.")
            }
        }
    }

    private func summarySection(_ summary: GoalSummary) -> some View {
        VStack(spacing: 16) {
            // Progress ring
            ZStack {
                Circle()
                    .stroke(AppColors.background, lineWidth: 12)
                    .frame(width: 120, height: 120)

                Circle()
                    .trim(from: 0, to: summary.progress)
                    .stroke(
                        AppColors.gradientPrimary,
                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                    )
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 4) {
                    Text("\(Int(summary.progress * 100))%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(AppColors.textPrimary)

                    Text("saved")
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }

            HStack(spacing: 40) {
                VStack(spacing: 4) {
                    Text(summary.currentAmount.currencyString)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)

                    Text("Current")
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }

                VStack(spacing: 4) {
                    Text(goal.targetAmount.currencyString)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(AppColors.textPrimary)

                    Text("Target")
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }

                VStack(spacing: 4) {
                    Text((goal.targetAmount - summary.currentAmount).currencyString)
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.orange)

                    Text("Remaining")
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }

            if let targetDate = goal.targetDate {
                Text("Target: \(targetDate.formatted(date: .long, time: .omitted))")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Monthly Activity")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            let monthlyData = viewModel.monthlyData(for: goal)

            if monthlyData.isEmpty {
                Text("No data yet")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                Chart(monthlyData) { data in
                    BarMark(
                        x: .value("Month", data.monthName),
                        y: .value("Amount", data.contributions)
                    )
                    .foregroundStyle(.green)

                    BarMark(
                        x: .value("Month", data.monthName),
                        y: .value("Amount", -data.expenses)
                    )
                    .foregroundStyle(.red)
                }
                .frame(height: 200)
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var transactionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Transactions")
                    .font(.headline)
                    .foregroundStyle(AppColors.textPrimary)

                Spacer()

                Button {
                    showAddTransaction = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(AppColors.primary)
                }
            }

            if transactions.isEmpty {
                Text("No transactions yet")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 8) {
                    ForEach(transactions, id: \.id) { transaction in
                        HStack(spacing: 12) {
                            Image(systemName: transaction.transactionType.icon)
                                .foregroundStyle(transaction.transactionType == .contribution ? .green : .red)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(transaction.note.isEmpty ? transaction.transactionType.displayName : transaction.note)
                                    .font(.subheadline)
                                    .foregroundStyle(AppColors.textPrimary)

                                Text(transaction.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textSecondary)
                            }

                            Spacer()

                            Text("\(transaction.transactionType == .contribution ? "+" : "-")\(transaction.amount.currencyString)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(transaction.transactionType == .contribution ? .green : .red)
                        }
                        .padding(.vertical, 8)

                        if transaction.id != transactions.last?.id {
                            Divider()
                        }
                    }
                }
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Add Transaction View

struct AddTransactionView: View {
    let goalID: String
    @ObservedObject var viewModel: BudgetViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var transactionType: BudgetTransactionType = .contribution
    @State private var amount = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var category = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $transactionType) {
                        ForEach(BudgetTransactionType.allCases, id: \.self) { type in
                            Label(type.displayName, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("$")
                        TextField("Amount", text: $amount)
                            .keyboardType(.decimalPad)
                    }

                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }

                Section {
                    TextField("Note (optional)", text: $note)
                    TextField("Category (optional)", text: $category)
                }
            }
            .navigationTitle("Add Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveTransaction()
                    }
                    .disabled(amount.isEmpty)
                }
            }
        }
    }

    private func saveTransaction() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName,
              let amountValue = Double(amount) else { return }

        let transaction = BudgetTransaction(
            goalID: goalID,
            transactionType: transactionType,
            amount: amountValue,
            date: date,
            note: note,
            category: category,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addTransaction(transaction)
        dismiss()
    }
}

#Preview {
    BudgetsView()
        .environmentObject(AppState())
}
