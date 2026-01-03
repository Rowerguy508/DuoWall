import Foundation
import SwiftData

@MainActor
final class MealsViewModel: ObservableObject {
    @Published var mealEntries: [MealEntry] = []
    @Published var recipes: [Recipe] = []
    @Published var groceryItems: [GroceryItem] = []
    @Published var selectedWeekStart: Date = Date().startOfWeek
    @Published var isLoading = false
    @Published var error: String?

    private var modelContext: ModelContext?
    private let cloudKitManager = CloudKitManager.shared

    var weekDays: [Date] {
        (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: selectedWeekStart) }
    }

    var currentWeekMeals: [Date: [MealType: MealEntry]] {
        var result: [Date: [MealType: MealEntry]] = [:]

        for day in weekDays {
            result[day.startOfDay] = [:]
        }

        for meal in mealEntries {
            let dayStart = meal.date.startOfDay
            if weekDays.contains(where: { $0.startOfDay == dayStart }) {
                if result[dayStart] == nil {
                    result[dayStart] = [:]
                }
                result[dayStart]?[meal.mealType] = meal
            }
        }

        return result
    }

    var uncheckedGroceryItems: [GroceryItem] {
        groceryItems.filter { !$0.isChecked }
    }

    var groceryItemsByCategory: [GroceryCategory: [GroceryItem]] {
        Dictionary(grouping: uncheckedGroceryItems) { $0.category }
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func loadData(coupleSpaceID: String, userRecordName: String) {
        guard let context = modelContext else { return }

        // Load meals for current week
        let weekStart = selectedWeekStart
        let weekEnd = selectedWeekStart.endOfWeek

        let mealPredicate = #Predicate<MealEntry> { meal in
            meal.coupleSpaceID == coupleSpaceID &&
            meal.date >= weekStart &&
            meal.date <= weekEnd &&
            (meal.visibilityRaw == "public" || meal.ownerUserRecordName == userRecordName)
        }

        let mealDescriptor = FetchDescriptor<MealEntry>(predicate: mealPredicate, sortBy: [SortDescriptor(\.date)])
        mealEntries = (try? context.fetch(mealDescriptor)) ?? []

        // Load recipes
        let recipePredicate = #Predicate<Recipe> { recipe in
            recipe.coupleSpaceID == coupleSpaceID &&
            (recipe.visibilityRaw == "public" || recipe.ownerUserRecordName == userRecordName)
        }

        let recipeDescriptor = FetchDescriptor<Recipe>(predicate: recipePredicate, sortBy: [SortDescriptor(\.title)])
        recipes = (try? context.fetch(recipeDescriptor)) ?? []

        // Load grocery items
        let groceryPredicate = #Predicate<GroceryItem> { item in
            item.coupleSpaceID == coupleSpaceID &&
            (item.visibilityRaw == "public" || item.ownerUserRecordName == userRecordName)
        }

        let groceryDescriptor = FetchDescriptor<GroceryItem>(predicate: groceryPredicate, sortBy: [SortDescriptor(\.categoryRaw)])
        groceryItems = (try? context.fetch(groceryDescriptor)) ?? []
    }

    func addMeal(_ meal: MealEntry) {
        guard let context = modelContext else { return }

        context.insert(meal)
        try? context.save()
        mealEntries.append(meal)

        // Sync to CloudKit
        Task {
            _ = try? await cloudKitManager.save(record: meal.toCKRecord())
        }
    }

    func updateMeal(_ meal: MealEntry) {
        guard let context = modelContext else { return }

        meal.updatedAt = Date()
        try? context.save()

        if let index = mealEntries.firstIndex(where: { $0.id == meal.id }) {
            mealEntries[index] = meal
        }

        Task {
            _ = try? await cloudKitManager.save(record: meal.toCKRecord())
        }
    }

    func deleteMeal(_ meal: MealEntry) {
        guard let context = modelContext else { return }

        mealEntries.removeAll { $0.id == meal.id }
        context.delete(meal)
        try? context.save()

        if let recordID = meal.cloudKitRecordID {
            Task {
                try? await cloudKitManager.delete(recordID: CKRecord.ID(recordName: recordID))
            }
        }
    }

    func addRecipe(_ recipe: Recipe) {
        guard let context = modelContext else { return }

        context.insert(recipe)
        try? context.save()
        recipes.append(recipe)
    }

    func deleteRecipe(_ recipe: Recipe) {
        guard let context = modelContext else { return }

        recipes.removeAll { $0.id == recipe.id }
        context.delete(recipe)
        try? context.save()
    }

    func addGroceryItem(_ item: GroceryItem) {
        guard let context = modelContext else { return }

        context.insert(item)
        try? context.save()
        groceryItems.append(item)

        Task {
            _ = try? await cloudKitManager.save(record: item.toCKRecord())
        }
    }

    func toggleGroceryItem(_ item: GroceryItem) {
        guard let context = modelContext else { return }

        item.isChecked.toggle()
        item.updatedAt = Date()
        try? context.save()

        if let index = groceryItems.firstIndex(where: { $0.id == item.id }) {
            groceryItems[index] = item
        }

        Task {
            _ = try? await cloudKitManager.save(record: item.toCKRecord())
        }
    }

    func deleteGroceryItem(_ item: GroceryItem) {
        guard let context = modelContext else { return }

        groceryItems.removeAll { $0.id == item.id }
        context.delete(item)
        try? context.save()

        if let recordID = item.cloudKitRecordID {
            Task {
                try? await cloudKitManager.delete(recordID: CKRecord.ID(recordName: recordID))
            }
        }
    }

    func generateGroceryList() {
        guard let context = modelContext else { return }

        let newItems = GroceryListGenerator.generateFromMeals(mealEntries, existingItems: groceryItems)

        for item in newItems where !groceryItems.contains(where: { $0.id == item.id }) {
            context.insert(item)
            groceryItems.append(item)
        }

        try? context.save()
    }

    func clearCheckedItems() {
        guard let context = modelContext else { return }

        let checkedItems = groceryItems.filter { $0.isChecked }
        for item in checkedItems {
            groceryItems.removeAll { $0.id == item.id }
            context.delete(item)
        }

        try? context.save()
    }

    func goToPreviousWeek() {
        selectedWeekStart = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: selectedWeekStart) ?? selectedWeekStart
    }

    func goToNextWeek() {
        selectedWeekStart = Calendar.current.date(byAdding: .weekOfYear, value: 1, to: selectedWeekStart) ?? selectedWeekStart
    }

    func goToCurrentWeek() {
        selectedWeekStart = Date().startOfWeek
    }
}
