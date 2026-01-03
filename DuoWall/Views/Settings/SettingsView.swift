import SwiftUI
import SwiftData
import CloudKit

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var cloudKitManager: CloudKitManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @StateObject private var viewModel = CoupleSpaceViewModel()

    @State private var showShareSheet = false
    @State private var shareToPresent: CKShare?
    @State private var showResetAlert = false
    @State private var showDebugMenu = false

    var body: some View {
        NavigationStack {
            Form {
                // Connection status
                Section {
                    HStack {
                        Image(systemName: cloudKitManager.isSignedIn ? "checkmark.icloud.fill" : "xmark.icloud.fill")
                            .foregroundStyle(cloudKitManager.isSignedIn ? .green : .red)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("iCloud Status")
                                .font(.body)
                            Text(cloudKitManager.isSignedIn ? "Connected" : "Not signed in")
                                .font(.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }

                        Spacer()

                        if !cloudKitManager.isSignedIn {
                            Button("Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.caption)
                        }
                    }
                } header: {
                    Text("Account")
                }

                // Couple Space
                Section {
                    if viewModel.isConnected {
                        HStack {
                            Image(systemName: "person.2.fill")
                                .foregroundStyle(.green)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Partner Connected")
                                    .font(.body)
                                Text("Sharing data with your partner")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textSecondary)
                            }
                        }
                    } else {
                        HStack {
                            Image(systemName: "person.badge.plus")
                                .foregroundStyle(.orange)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Invite Pending")
                                    .font(.body)
                                Text("Waiting for partner to accept")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textSecondary)
                            }
                        }

                        Button {
                            Task {
                                if let share = await viewModel.createShareLink() {
                                    shareToPresent = share
                                    showShareSheet = true
                                }
                            }
                        } label: {
                            Label("Send Invite Link", systemImage: "square.and.arrow.up")
                        }
                    }
                } header: {
                    Text("Couple Space")
                }

                // Diet Restrictions
                Section {
                    NavigationLink {
                        DietRestrictionsView()
                    } label: {
                        Label("My Diet Restrictions", systemImage: "leaf.fill")
                    }

                    NavigationLink {
                        DietRestrictionsView(isPartner: true)
                    } label: {
                        Label("Partner's Restrictions", systemImage: "heart.fill")
                    }
                } header: {
                    Text("Preferences")
                }

                // App Info
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(AppColors.textSecondary)
                    }

                    HStack {
                        Text("Build")
                        Spacer()
                        Text("1")
                            .foregroundStyle(AppColors.textSecondary)
                    }
                } header: {
                    Text("About")
                }

                // Debug (only in development)
                #if DEBUG
                Section {
                    Button {
                        showDebugMenu = true
                    } label: {
                        Label("Debug Menu", systemImage: "ant.fill")
                    }
                } header: {
                    Text("Developer")
                }
                #endif

                // Reset
                Section {
                    Button(role: .destructive) {
                        showResetAlert = true
                    } label: {
                        Label("Reset App", systemImage: "trash")
                            .foregroundStyle(.red)
                    }
                } footer: {
                    Text("This will clear all local data and sign you out of your Couple Space.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let share = shareToPresent {
                    CloudSharingView(share: share, container: CKContainer(identifier: "iCloud.com.yourteam.DuoWall"))
                }
            }
            .sheet(isPresented: $showDebugMenu) {
                DebugMenuView()
            }
            .alert("Reset App?", isPresented: $showResetAlert) {
                Button("Reset", role: .destructive) {
                    resetApp()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will delete all local data. Cloud data will remain but you'll need to reconnect.")
            }
            .onAppear {
                viewModel.setModelContext(modelContext)
                Task {
                    await viewModel.loadCoupleSpace()
                }
            }
        }
    }

    private func resetApp() {
        // Clear UserDefaults
        appState.reset()

        // Clear SwiftData
        // (In production, would iterate and delete all records)

        dismiss()
    }
}

// MARK: - Diet Restrictions View

struct DietRestrictionsView: View {
    var isPartner: Bool = false

    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext

    @State private var allergies: [String] = []
    @State private var dislikes: [String] = []
    @State private var avoid: [String] = []
    @State private var notes = ""

    @State private var newAllergy = ""
    @State private var newDislike = ""
    @State private var newAvoid = ""

    var body: some View {
        Form {
            Section {
                ForEach(allergies, id: \.self) { allergy in
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Text(allergy)
                    }
                }
                .onDelete { indexSet in
                    allergies.remove(atOffsets: indexSet)
                }

                HStack {
                    TextField("Add allergy", text: $newAllergy)
                    Button {
                        if !newAllergy.isEmpty {
                            allergies.append(newAllergy)
                            newAllergy = ""
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newAllergy.isEmpty)
                }
            } header: {
                Text("Allergies")
            } footer: {
                Text("Severe reactions - will show high priority warnings")
            }

            Section {
                ForEach(dislikes, id: \.self) { dislike in
                    HStack {
                        Image(systemName: "hand.thumbsdown.fill")
                            .foregroundStyle(.orange)
                        Text(dislike)
                    }
                }
                .onDelete { indexSet in
                    dislikes.remove(atOffsets: indexSet)
                }

                HStack {
                    TextField("Add dislike", text: $newDislike)
                    Button {
                        if !newDislike.isEmpty {
                            dislikes.append(newDislike)
                            newDislike = ""
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newDislike.isEmpty)
                }
            } header: {
                Text("Dislikes")
            } footer: {
                Text("Strong preferences to avoid")
            }

            Section {
                ForEach(avoid, id: \.self) { item in
                    HStack {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.yellow)
                        Text(item)
                    }
                }
                .onDelete { indexSet in
                    avoid.remove(atOffsets: indexSet)
                }

                HStack {
                    TextField("Add item to avoid", text: $newAvoid)
                    Button {
                        if !newAvoid.isEmpty {
                            avoid.append(newAvoid)
                            newAvoid = ""
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newAvoid.isEmpty)
                }
            } header: {
                Text("Avoid / Limit")
            } footer: {
                Text("Items to reduce or avoid when possible")
            }

            Section {
                TextField("Additional notes", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
            } header: {
                Text("Notes")
            } footer: {
                Text("Any other dietary notes (e.g., 'Peanuts are OK')")
            }

            if !isPartner {
                Section {
                    Button {
                        loadDefaultRestrictions()
                    } label: {
                        Label("Load Example Restrictions", systemImage: "arrow.down.circle")
                    }
                }
            }
        }
        .navigationTitle(isPartner ? "Partner's Diet" : "My Diet")
        .onAppear {
            loadRestrictions()
        }
        .onDisappear {
            saveRestrictions()
        }
    }

    private func loadRestrictions() {
        // Load from profile (simplified - would query SwiftData)
        let defaults = DietRestriction.defaultRestrictions
        allergies = defaults.allergies
        dislikes = defaults.dislikes
        avoid = defaults.avoid
        notes = defaults.notes
    }

    private func loadDefaultRestrictions() {
        let defaults = DietRestriction.defaultRestrictions
        allergies = defaults.allergies
        dislikes = defaults.dislikes
        avoid = defaults.avoid
        notes = defaults.notes
    }

    private func saveRestrictions() {
        // Would save to PersonProfile in SwiftData
    }
}

// MARK: - Debug Menu View

struct DebugMenuView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Seed Data") {
                    Button {
                        seedMeals()
                    } label: {
                        Label("Add Sample Meals", systemImage: "fork.knife")
                    }

                    Button {
                        seedTasks()
                    } label: {
                        Label("Add Sample Tasks", systemImage: "checklist")
                    }

                    Button {
                        seedBudgetGoals()
                    } label: {
                        Label("Add Sample Budget Goals", systemImage: "dollarsign.circle")
                    }
                }

                Section("State") {
                    HStack {
                        Text("Couple Space ID")
                        Spacer()
                        Text(appState.coupleSpaceID ?? "None")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("User Record Name")
                        Spacer()
                        Text(appState.currentUserRecordName ?? "None")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Onboarding Complete")
                        Spacer()
                        Text(appState.hasCompletedOnboarding ? "Yes" : "No")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Actions") {
                    Button("Clear All Local Data", role: .destructive) {
                        clearAllData()
                    }

                    Button("Reset Onboarding", role: .destructive) {
                        appState.hasCompletedOnboarding = false
                        dismiss()
                    }
                }
            }
            .navigationTitle("Debug Menu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func seedMeals() {
        guard let spaceID = appState.coupleSpaceID ?? "debug-space",
              let userRecordName = appState.currentUserRecordName ?? "debug-user" else { return }

        let meals = [
            ("Avocado Toast", MealType.breakfast, ["2 slices bread", "1 avocado", "2 eggs", "salt", "pepper"]),
            ("Greek Salad", MealType.lunch, ["lettuce", "cucumber", "tomatoes", "feta cheese", "olives", "olive oil"]),
            ("Grilled Chicken", MealType.dinner, ["2 chicken breasts", "lemon", "garlic", "rosemary", "olive oil"]),
            ("Smoothie Bowl", MealType.breakfast, ["1 banana", "1 cup berries", "yogurt", "granola", "honey"]),
            ("Turkey Wrap", MealType.lunch, ["tortilla", "turkey", "lettuce", "tomato", "cheese", "mustard"])
        ]

        let calendar = Calendar.current

        for (index, (title, mealType, ingredients)) in meals.enumerated() {
            let date = calendar.date(byAdding: .day, value: index % 7, to: Date().startOfWeek)!

            let meal = MealEntry(
                date: date,
                mealType: mealType,
                title: title,
                notes: "Sample meal for testing",
                servings: 2,
                nutrition: NutritionInfo(calories: 400 + index * 50, protein: 20 + index * 5, carbs: 30, fat: 15),
                ingredients: ingredients,
                steps: ["Prepare ingredients", "Cook", "Serve"],
                ownerUserRecordName: userRecordName,
                coupleSpaceID: spaceID
            )

            modelContext.insert(meal)
        }

        try? modelContext.save()
        appState.showToast("Sample meals added!")
    }

    private func seedTasks() {
        guard let spaceID = appState.coupleSpaceID ?? "debug-space",
              let userRecordName = appState.currentUserRecordName ?? "debug-user" else { return }

        let tasks = [
            ("Buy groceries", TaskAssignee.both, RecurrenceRule.weekly),
            ("Clean bathroom", TaskAssignee.me, RecurrenceRule.weekly),
            ("Water plants", TaskAssignee.partner, RecurrenceRule.biweekly),
            ("Pay rent", TaskAssignee.both, RecurrenceRule.monthly),
            ("Plan date night", TaskAssignee.both, RecurrenceRule.none),
            ("Book dentist appointment", TaskAssignee.me, RecurrenceRule.none)
        ]

        let calendar = Calendar.current

        for (index, (title, assignee, recurrence)) in tasks.enumerated() {
            let dueDate = calendar.date(byAdding: .day, value: index, to: Date())

            let task = TaskItem(
                title: title,
                notes: "Sample task for testing",
                dueDate: dueDate,
                recurrenceRule: recurrence,
                assignee: assignee,
                ownerUserRecordName: userRecordName,
                coupleSpaceID: spaceID
            )

            modelContext.insert(task)
        }

        try? modelContext.save()
        appState.showToast("Sample tasks added!")
    }

    private func seedBudgetGoals() {
        guard let spaceID = appState.coupleSpaceID ?? "debug-space",
              let userRecordName = appState.currentUserRecordName ?? "debug-user" else { return }

        let goals = [
            ("Trip to Madrid", 3000.0),
            ("New Couch", 1500.0),
            ("Emergency Fund", 5000.0)
        ]

        let calendar = Calendar.current

        for (title, targetAmount) in goals {
            let targetDate = calendar.date(byAdding: .month, value: 6, to: Date())

            let goal = BudgetGoal(
                title: title,
                notes: "Sample savings goal",
                targetAmount: targetAmount,
                targetDate: targetDate,
                ownerUserRecordName: userRecordName,
                coupleSpaceID: spaceID
            )

            modelContext.insert(goal)

            // Add some transactions
            for i in 0..<3 {
                let transaction = BudgetTransaction(
                    goalID: goal.id,
                    transactionType: .contribution,
                    amount: Double((i + 1) * 100),
                    date: calendar.date(byAdding: .day, value: -i * 7, to: Date())!,
                    note: "Weekly contribution",
                    ownerUserRecordName: userRecordName,
                    coupleSpaceID: spaceID
                )
                modelContext.insert(transaction)
            }
        }

        try? modelContext.save()
        appState.showToast("Sample budget goals added!")
    }

    private func clearAllData() {
        // Would delete all SwiftData records
        try? modelContext.delete(model: MealEntry.self)
        try? modelContext.delete(model: TaskItem.self)
        try? modelContext.delete(model: BudgetGoal.self)
        try? modelContext.delete(model: BudgetTransaction.self)
        try? modelContext.delete(model: GroceryItem.self)
        try? modelContext.save()

        appState.showToast("All data cleared!")
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
        .environmentObject(CloudKitManager.shared)
}
