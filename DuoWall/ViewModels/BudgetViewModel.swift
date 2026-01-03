import Foundation
import SwiftData
import CloudKit

@MainActor
final class BudgetViewModel: ObservableObject {
    @Published var goals: [BudgetGoal] = []
    @Published var transactions: [BudgetTransaction] = []
    @Published var selectedGoal: BudgetGoal?
    @Published var isLoading = false
    @Published var error: String?

    private var modelContext: ModelContext?
    private let cloudKitManager = CloudKitManager.shared

    var goalSummaries: [GoalSummary] {
        goals.map { goal in
            let goalTransactions = transactions.filter { $0.goalID == goal.id }
            let totalContributions = goalTransactions
                .filter { $0.transactionType == .contribution }
                .reduce(0) { $0 + $1.amount }
            let totalExpenses = goalTransactions
                .filter { $0.transactionType == .expense }
                .reduce(0) { $0 + $1.amount }

            let currentAmount = totalContributions - totalExpenses
            let progress = goal.targetAmount > 0 ? currentAmount / goal.targetAmount : 0

            return GoalSummary(
                goal: goal,
                currentAmount: currentAmount,
                totalContributions: totalContributions,
                totalExpenses: totalExpenses,
                progress: min(1.0, max(0, progress)),
                transactionCount: goalTransactions.count
            )
        }
    }

    var totalSavings: Double {
        goalSummaries.reduce(0) { $0 + $1.currentAmount }
    }

    var totalTargets: Double {
        goals.reduce(0) { $0 + $1.targetAmount }
    }

    var recentTransactions: [BudgetTransaction] {
        Array(transactions.sorted { $0.date > $1.date }.prefix(10))
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func loadData(coupleSpaceID: String, userRecordName: String) {
        guard let context = modelContext else { return }

        // Load goals
        let goalPredicate = #Predicate<BudgetGoal> { goal in
            goal.coupleSpaceID == coupleSpaceID &&
            (goal.visibilityRaw == "public" || goal.ownerUserRecordName == userRecordName)
        }

        let goalDescriptor = FetchDescriptor<BudgetGoal>(predicate: goalPredicate, sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        goals = (try? context.fetch(goalDescriptor)) ?? []

        // Load transactions
        let transactionPredicate = #Predicate<BudgetTransaction> { transaction in
            transaction.coupleSpaceID == coupleSpaceID &&
            (transaction.visibilityRaw == "public" || transaction.ownerUserRecordName == userRecordName)
        }

        let transactionDescriptor = FetchDescriptor<BudgetTransaction>(predicate: transactionPredicate, sortBy: [SortDescriptor(\.date, order: .reverse)])
        transactions = (try? context.fetch(transactionDescriptor)) ?? []
    }

    func addGoal(_ goal: BudgetGoal) {
        guard let context = modelContext else { return }

        context.insert(goal)
        try? context.save()
        goals.append(goal)

        Task {
            _ = try? await cloudKitManager.save(record: goal.toCKRecord())
        }
    }

    func updateGoal(_ goal: BudgetGoal) {
        guard let context = modelContext else { return }

        goal.updatedAt = Date()
        try? context.save()

        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        }

        Task {
            _ = try? await cloudKitManager.save(record: goal.toCKRecord())
        }
    }

    func deleteGoal(_ goal: BudgetGoal) {
        guard let context = modelContext else { return }

        // Delete associated transactions
        let goalTransactions = transactions.filter { $0.goalID == goal.id }
        for transaction in goalTransactions {
            transactions.removeAll { $0.id == transaction.id }
            context.delete(transaction)
        }

        goals.removeAll { $0.id == goal.id }
        context.delete(goal)
        try? context.save()

        if let recordID = goal.cloudKitRecordID {
            Task {
                try? await cloudKitManager.delete(recordID: CKRecord.ID(recordName: recordID))
            }
        }
    }

    func addTransaction(_ transaction: BudgetTransaction) {
        guard let context = modelContext else { return }

        context.insert(transaction)
        try? context.save()
        transactions.append(transaction)

        Task {
            _ = try? await cloudKitManager.save(record: transaction.toCKRecord())
        }
    }

    func deleteTransaction(_ transaction: BudgetTransaction) {
        guard let context = modelContext else { return }

        transactions.removeAll { $0.id == transaction.id }
        context.delete(transaction)
        try? context.save()

        if let recordID = transaction.cloudKitRecordID {
            Task {
                try? await cloudKitManager.delete(recordID: CKRecord.ID(recordName: recordID))
            }
        }
    }

    func transactionsForGoal(_ goal: BudgetGoal) -> [BudgetTransaction] {
        transactions.filter { $0.goalID == goal.id }.sorted { $0.date > $1.date }
    }

    func monthlyData(for goal: BudgetGoal) -> [MonthlyData] {
        let calendar = Calendar.current
        let goalTransactions = transactionsForGoal(goal)

        var monthlyMap: [Date: (contributions: Double, expenses: Double)] = [:]

        for transaction in goalTransactions {
            let components = calendar.dateComponents([.year, .month], from: transaction.date)
            let monthStart = calendar.date(from: components)!

            var existing = monthlyMap[monthStart] ?? (0, 0)

            if transaction.transactionType == .contribution {
                existing.contributions += transaction.amount
            } else {
                existing.expenses += transaction.amount
            }

            monthlyMap[monthStart] = existing
        }

        return monthlyMap.map { date, amounts in
            MonthlyData(
                month: date,
                contributions: amounts.contributions,
                expenses: amounts.expenses
            )
        }.sorted { $0.month < $1.month }
    }
}

// MARK: - Summary Types

struct GoalSummary: Identifiable {
    let goal: BudgetGoal
    let currentAmount: Double
    let totalContributions: Double
    let totalExpenses: Double
    let progress: Double
    let transactionCount: Int

    var id: String { goal.id }
}

struct MonthlyData: Identifiable {
    let month: Date
    let contributions: Double
    let expenses: Double

    var id: Date { month }

    var net: Double { contributions - expenses }

    var monthName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: month)
    }
}
