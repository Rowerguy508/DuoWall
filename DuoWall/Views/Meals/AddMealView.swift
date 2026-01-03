import SwiftUI

struct AddMealView: View {
    @ObservedObject var viewModel: MealsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var mealType: MealType = .dinner
    @State private var date = Date()
    @State private var servings = 2
    @State private var store: GroceryStore = .any
    @State private var visibility: Visibility = .publicVisible

    @State private var ingredientsText = ""
    @State private var stepsText = ""

    @State private var calories: String = ""
    @State private var protein: String = ""
    @State private var carbs: String = ""
    @State private var fat: String = ""

    @State private var warnings: CombinedWarnings?
    @State private var showWarnings = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Meal Info") {
                    TextField("Meal Name", text: $title)

                    Picker("Type", selection: $mealType) {
                        ForEach(MealType.allCases, id: \.self) { type in
                            Label(type.displayName, systemImage: type.icon)
                                .tag(type)
                        }
                    }

                    DatePicker("Date", selection: $date, displayedComponents: .date)

                    Stepper("Servings: \(servings)", value: $servings, in: 1...12)
                }

                Section("Ingredients (one per line)") {
                    TextEditor(text: $ingredientsText)
                        .frame(minHeight: 100)
                        .onChange(of: ingredientsText) { _, _ in
                            checkRestrictions()
                        }

                    if let warnings = warnings, warnings.hasWarnings {
                        Button {
                            showWarnings = true
                        } label: {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(warnings.highSeverityCount > 0 ? .red : .orange)
                                Text("\(warnings.allWarnings.count) diet restriction warning(s)")
                                    .foregroundStyle(AppColors.textPrimary)
                            }
                        }
                    }
                }

                Section("Steps (one per line)") {
                    TextEditor(text: $stepsText)
                        .frame(minHeight: 100)
                }

                Section("Nutrition (optional)") {
                    HStack {
                        Text("Calories")
                        Spacer()
                        TextField("0", text: $calories)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }

                    HStack {
                        Text("Protein (g)")
                        Spacer()
                        TextField("0", text: $protein)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }

                    HStack {
                        Text("Carbs (g)")
                        Spacer()
                        TextField("0", text: $carbs)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }

                    HStack {
                        Text("Fat (g)")
                        Spacer()
                        TextField("0", text: $fat)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                }

                Section("Options") {
                    Picker("Store", selection: $store) {
                        ForEach(GroceryStore.allCases, id: \.self) { store in
                            Text(store.displayName).tag(store)
                        }
                    }

                    Picker("Visibility", selection: $visibility) {
                        ForEach(Visibility.allCases, id: \.self) { vis in
                            Label(vis.displayName, systemImage: vis.icon)
                                .tag(vis)
                        }
                    }
                }

                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Add Meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveMeal()
                    }
                    .disabled(title.isEmpty)
                }
            }
            .alert("Diet Restriction Warnings", isPresented: $showWarnings) {
                Button("Save Anyway") {
                    saveMeal()
                }
                Button("Edit Ingredients", role: .cancel) { }
            } message: {
                if let warnings = warnings {
                    Text(warningsMessage(warnings))
                }
            }
        }
    }

    private var ingredients: [String] {
        ingredientsText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private var steps: [String] {
        stepsText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func checkRestrictions() {
        let restrictions = DietRestriction.defaultRestrictions
        warnings = DietRestrictionChecker.checkForBothPartners(
            ingredients: ingredients,
            myRestrictions: restrictions,
            partnerRestrictions: nil // Would load partner's restrictions
        )
    }

    private func warningsMessage(_ warnings: CombinedWarnings) -> String {
        let items = warnings.allWarnings.map { warning in
            "\(warning.ingredient): \(warning.type.rawValue) (\(warning.restriction))"
        }
        return items.joined(separator: "\n")
    }

    private func saveMeal() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        let nutrition = NutritionInfo(
            calories: Int(calories),
            protein: Int(protein),
            carbs: Int(carbs),
            fat: Int(fat)
        )

        let meal = MealEntry(
            date: date,
            mealType: mealType,
            title: title,
            notes: notes,
            servings: servings,
            nutrition: nutrition,
            ingredients: ingredients,
            steps: steps,
            store: store,
            visibility: visibility,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addMeal(meal)
        dismiss()
    }
}

// MARK: - Meal Detail View

struct MealDetailView: View {
    let meal: MealEntry
    @ObservedObject var viewModel: MealsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(meal.mealType.displayName, systemImage: meal.mealType.icon)
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(mealTypeColor)
                                .clipShape(Capsule())

                            Spacer()

                            Label(meal.visibility.displayName, systemImage: meal.visibility.icon)
                                .font(.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }

                        Text(meal.title)
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundStyle(AppColors.textPrimary)

                        HStack {
                            Label(meal.date.relativeString, systemImage: "calendar")
                            Text("•")
                            Label("\(meal.servings) servings", systemImage: "person.2")
                        }
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)
                    }
                    .padding()
                    .background(AppColors.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Nutrition
                    if meal.calories != nil || meal.protein != nil {
                        nutritionSection
                    }

                    // Ingredients
                    if !meal.ingredients.isEmpty {
                        ingredientsSection
                    }

                    // Steps
                    if !meal.steps.isEmpty {
                        stepsSection
                    }

                    // Notes
                    if !meal.notes.isEmpty {
                        notesSection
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

                ToolbarItem(placement: .destructiveAction) {
                    Button {
                        showDeleteAlert = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }
            }
            .alert("Delete Meal?", isPresented: $showDeleteAlert) {
                Button("Delete", role: .destructive) {
                    viewModel.deleteMeal(meal)
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This action cannot be undone.")
            }
        }
    }

    private var mealTypeColor: Color {
        switch meal.mealType {
        case .breakfast: return .orange
        case .lunch: return .green
        case .dinner: return .purple
        }
    }

    private var nutritionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Nutrition")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            HStack(spacing: 16) {
                if let cal = meal.calories {
                    NutritionBadge(value: "\(cal)", label: "cal", color: .orange)
                }
                if let protein = meal.protein {
                    NutritionBadge(value: "\(protein)g", label: "protein", color: .red)
                }
                if let carbs = meal.carbs {
                    NutritionBadge(value: "\(carbs)g", label: "carbs", color: .blue)
                }
                if let fat = meal.fat {
                    NutritionBadge(value: "\(fat)g", label: "fat", color: .yellow)
                }
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ingredients")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(meal.ingredients, id: \.self) { ingredient in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 6))
                            .foregroundStyle(AppColors.primary)
                            .padding(.top, 6)

                        Text(ingredient)
                            .font(.body)
                            .foregroundStyle(AppColors.textPrimary)
                    }
                }
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Instructions")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(meal.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(AppColors.primary)
                            .clipShape(Circle())

                        Text(step)
                            .font(.body)
                            .foregroundStyle(AppColors.textPrimary)
                    }
                }
            }
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notes")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            Text(meal.notes)
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
        }
        .padding()
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct NutritionBadge: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline)
                .foregroundStyle(color)

            Text(label)
                .font(.caption2)
                .foregroundStyle(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    AddMealView(viewModel: MealsViewModel())
        .environmentObject(AppState())
}
