import Foundation
import SwiftData

// MARK: - CoupleSpace
@Model
final class CoupleSpace {
    @Attribute(.unique) var id: String
    var createdAt: Date
    var ownerUserRecordName: String
    var partnerUserRecordName: String?
    var isConnected: Bool
    var cloudKitRecordID: String?
    var shareURL: String?

    init(
        id: String = UUID().uuidString,
        createdAt: Date = Date(),
        ownerUserRecordName: String,
        partnerUserRecordName: String? = nil,
        isConnected: Bool = false,
        cloudKitRecordID: String? = nil,
        shareURL: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.ownerUserRecordName = ownerUserRecordName
        self.partnerUserRecordName = partnerUserRecordName
        self.isConnected = isConnected
        self.cloudKitRecordID = cloudKitRecordID
        self.shareURL = shareURL
    }
}

// MARK: - PersonProfile
@Model
final class PersonProfile {
    @Attribute(.unique) var userRecordName: String
    var displayName: String
    var allergiesData: Data?
    var dislikesData: Data?
    var avoidData: Data?
    var restrictionNotes: String
    var dailyCalorieTarget: Int?
    var proteinTarget: Int?
    var carbsTarget: Int?
    var fatTarget: Int?
    var updatedAt: Date
    var coupleSpaceID: String?

    var allergies: [String] {
        get {
            guard let data = allergiesData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            allergiesData = try? JSONEncoder().encode(newValue)
        }
    }

    var dislikes: [String] {
        get {
            guard let data = dislikesData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            dislikesData = try? JSONEncoder().encode(newValue)
        }
    }

    var avoid: [String] {
        get {
            guard let data = avoidData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            avoidData = try? JSONEncoder().encode(newValue)
        }
    }

    var dietRestrictions: DietRestriction {
        get {
            DietRestriction(
                allergies: allergies,
                dislikes: dislikes,
                avoid: avoid,
                notes: restrictionNotes
            )
        }
        set {
            allergies = newValue.allergies
            dislikes = newValue.dislikes
            avoid = newValue.avoid
            restrictionNotes = newValue.notes
        }
    }

    var macroTargets: MacroTargets? {
        get {
            guard let calories = dailyCalorieTarget,
                  let protein = proteinTarget,
                  let carbs = carbsTarget,
                  let fat = fatTarget else { return nil }
            return MacroTargets(
                dailyCalories: calories,
                proteinGrams: protein,
                carbsGrams: carbs,
                fatGrams: fat
            )
        }
        set {
            dailyCalorieTarget = newValue?.dailyCalories
            proteinTarget = newValue?.proteinGrams
            carbsTarget = newValue?.carbsGrams
            fatTarget = newValue?.fatGrams
        }
    }

    init(
        userRecordName: String,
        displayName: String = "",
        dietRestrictions: DietRestriction = .empty,
        macroTargets: MacroTargets? = nil,
        coupleSpaceID: String? = nil
    ) {
        self.userRecordName = userRecordName
        self.displayName = displayName
        self.restrictionNotes = dietRestrictions.notes
        self.updatedAt = Date()
        self.coupleSpaceID = coupleSpaceID

        self.allergiesData = try? JSONEncoder().encode(dietRestrictions.allergies)
        self.dislikesData = try? JSONEncoder().encode(dietRestrictions.dislikes)
        self.avoidData = try? JSONEncoder().encode(dietRestrictions.avoid)

        self.dailyCalorieTarget = macroTargets?.dailyCalories
        self.proteinTarget = macroTargets?.proteinGrams
        self.carbsTarget = macroTargets?.carbsGrams
        self.fatTarget = macroTargets?.fatGrams
    }
}

// MARK: - MealEntry
@Model
final class MealEntry {
    @Attribute(.unique) var id: String
    var date: Date
    var mealTypeRaw: String
    var title: String
    var notes: String
    var servings: Int
    var calories: Int?
    var protein: Int?
    var carbs: Int?
    var fat: Int?
    var tagsData: Data?
    var ingredientsData: Data?
    var stepsData: Data?
    var storeRaw: String
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var createdAt: Date
    var updatedAt: Date
    var cloudKitRecordID: String?

    var mealType: MealType {
        get { MealType(rawValue: mealTypeRaw) ?? .dinner }
        set { mealTypeRaw = newValue.rawValue }
    }

    var store: GroceryStore {
        get { GroceryStore(rawValue: storeRaw) ?? .any }
        set { storeRaw = newValue.rawValue }
    }

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    var tags: [String] {
        get {
            guard let data = tagsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            tagsData = try? JSONEncoder().encode(newValue)
        }
    }

    var ingredients: [String] {
        get {
            guard let data = ingredientsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            ingredientsData = try? JSONEncoder().encode(newValue)
        }
    }

    var steps: [String] {
        get {
            guard let data = stepsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            stepsData = try? JSONEncoder().encode(newValue)
        }
    }

    var nutrition: NutritionInfo {
        get {
            NutritionInfo(calories: calories, protein: protein, carbs: carbs, fat: fat)
        }
        set {
            calories = newValue.calories
            protein = newValue.protein
            carbs = newValue.carbs
            fat = newValue.fat
        }
    }

    init(
        id: String = UUID().uuidString,
        date: Date,
        mealType: MealType,
        title: String,
        notes: String = "",
        servings: Int = 2,
        nutrition: NutritionInfo = .empty,
        tags: [String] = [],
        ingredients: [String] = [],
        steps: [String] = [],
        store: GroceryStore = .any,
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.date = date
        self.mealTypeRaw = mealType.rawValue
        self.title = title
        self.notes = notes
        self.servings = servings
        self.calories = nutrition.calories
        self.protein = nutrition.protein
        self.carbs = nutrition.carbs
        self.fat = nutrition.fat
        self.storeRaw = store.rawValue
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
        self.createdAt = Date()
        self.updatedAt = Date()

        self.tagsData = try? JSONEncoder().encode(tags)
        self.ingredientsData = try? JSONEncoder().encode(ingredients)
        self.stepsData = try? JSONEncoder().encode(steps)
    }
}

// MARK: - Recipe
@Model
final class Recipe {
    @Attribute(.unique) var id: String
    var title: String
    var notes: String
    var servings: Int
    var calories: Int?
    var protein: Int?
    var carbs: Int?
    var fat: Int?
    var tagsData: Data?
    var ingredientsData: Data?
    var stepsData: Data?
    var prepTimeMinutes: Int?
    var cookTimeMinutes: Int?
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var createdAt: Date
    var updatedAt: Date
    var cloudKitRecordID: String?

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    var tags: [String] {
        get {
            guard let data = tagsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            tagsData = try? JSONEncoder().encode(newValue)
        }
    }

    var ingredients: [String] {
        get {
            guard let data = ingredientsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            ingredientsData = try? JSONEncoder().encode(newValue)
        }
    }

    var steps: [String] {
        get {
            guard let data = stepsData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            stepsData = try? JSONEncoder().encode(newValue)
        }
    }

    var nutrition: NutritionInfo {
        get {
            NutritionInfo(calories: calories, protein: protein, carbs: carbs, fat: fat)
        }
        set {
            calories = newValue.calories
            protein = newValue.protein
            carbs = newValue.carbs
            fat = newValue.fat
        }
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        notes: String = "",
        servings: Int = 2,
        nutrition: NutritionInfo = .empty,
        tags: [String] = [],
        ingredients: [String] = [],
        steps: [String] = [],
        prepTimeMinutes: Int? = nil,
        cookTimeMinutes: Int? = nil,
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.servings = servings
        self.calories = nutrition.calories
        self.protein = nutrition.protein
        self.carbs = nutrition.carbs
        self.fat = nutrition.fat
        self.prepTimeMinutes = prepTimeMinutes
        self.cookTimeMinutes = cookTimeMinutes
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
        self.createdAt = Date()
        self.updatedAt = Date()

        self.tagsData = try? JSONEncoder().encode(tags)
        self.ingredientsData = try? JSONEncoder().encode(ingredients)
        self.stepsData = try? JSONEncoder().encode(steps)
    }
}

// MARK: - GroceryItem
@Model
final class GroceryItem {
    @Attribute(.unique) var id: String
    var name: String
    var quantity: String
    var categoryRaw: String
    var storeRaw: String
    var isChecked: Bool
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var updatedAt: Date
    var cloudKitRecordID: String?

    var category: GroceryCategory {
        get { GroceryCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var store: GroceryStore {
        get { GroceryStore(rawValue: storeRaw) ?? .any }
        set { storeRaw = newValue.rawValue }
    }

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        quantity: String = "1",
        category: GroceryCategory = .other,
        store: GroceryStore = .any,
        isChecked: Bool = false,
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.categoryRaw = category.rawValue
        self.storeRaw = store.rawValue
        self.isChecked = isChecked
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
        self.updatedAt = Date()
    }
}

// MARK: - TaskItem
@Model
final class TaskItem {
    @Attribute(.unique) var id: String
    var title: String
    var notes: String
    var dueDate: Date?
    var isComplete: Bool
    var recurrenceRuleRaw: String
    var customRecurrenceDays: Int?
    var assigneeRaw: String
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var createdAt: Date
    var updatedAt: Date
    var cloudKitRecordID: String?

    var recurrenceRule: RecurrenceRule {
        get { RecurrenceRule(rawValue: recurrenceRuleRaw) ?? .none }
        set { recurrenceRuleRaw = newValue.rawValue }
    }

    var assignee: TaskAssignee {
        get { TaskAssignee(rawValue: assigneeRaw) ?? .both }
        set { assigneeRaw = newValue.rawValue }
    }

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        isComplete: Bool = false,
        recurrenceRule: RecurrenceRule = .none,
        customRecurrenceDays: Int? = nil,
        assignee: TaskAssignee = .both,
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.isComplete = isComplete
        self.recurrenceRuleRaw = recurrenceRule.rawValue
        self.customRecurrenceDays = customRecurrenceDays
        self.assigneeRaw = assignee.rawValue
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

// MARK: - BudgetGoal
@Model
final class BudgetGoal {
    @Attribute(.unique) var id: String
    var title: String
    var notes: String
    var targetAmount: Double
    var targetDate: Date?
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var createdAt: Date
    var updatedAt: Date
    var cloudKitRecordID: String?

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        notes: String = "",
        targetAmount: Double,
        targetDate: Date? = nil,
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.targetAmount = targetAmount
        self.targetDate = targetDate
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

// MARK: - BudgetTransaction
@Model
final class BudgetTransaction {
    @Attribute(.unique) var id: String
    var goalID: String
    var transactionTypeRaw: String
    var amount: Double
    var date: Date
    var note: String
    var category: String
    var visibilityRaw: String
    var ownerUserRecordName: String
    var coupleSpaceID: String
    var cloudKitRecordID: String?

    var transactionType: BudgetTransactionType {
        get { BudgetTransactionType(rawValue: transactionTypeRaw) ?? .contribution }
        set { transactionTypeRaw = newValue.rawValue }
    }

    var visibility: Visibility {
        get { Visibility(rawValue: visibilityRaw) ?? .publicVisible }
        set { visibilityRaw = newValue.rawValue }
    }

    init(
        id: String = UUID().uuidString,
        goalID: String,
        transactionType: BudgetTransactionType,
        amount: Double,
        date: Date = Date(),
        note: String = "",
        category: String = "",
        visibility: Visibility = .publicVisible,
        ownerUserRecordName: String,
        coupleSpaceID: String
    ) {
        self.id = id
        self.goalID = goalID
        self.transactionTypeRaw = transactionType.rawValue
        self.amount = amount
        self.date = date
        self.note = note
        self.category = category
        self.visibilityRaw = visibility.rawValue
        self.ownerUserRecordName = ownerUserRecordName
        self.coupleSpaceID = coupleSpaceID
    }
}

// MARK: - LocationStatus
@Model
final class LocationStatus {
    @Attribute(.unique) var userRecordName: String
    var isSharingEnabled: Bool
    var accuracyModeRaw: String
    var expiryRaw: String
    var expiresAt: Date?
    var lastLatitude: Double?
    var lastLongitude: Double?
    var lastUpdatedAt: Date?
    var coupleSpaceID: String
    var cloudKitRecordID: String?

    var accuracyMode: LocationAccuracyMode {
        get { LocationAccuracyMode(rawValue: accuracyModeRaw) ?? .approximate }
        set { accuracyModeRaw = newValue.rawValue }
    }

    var expiry: LocationExpiry {
        get { LocationExpiry(rawValue: expiryRaw) ?? .oneHour }
        set { expiryRaw = newValue.rawValue }
    }

    init(
        userRecordName: String,
        isSharingEnabled: Bool = false,
        accuracyMode: LocationAccuracyMode = .approximate,
        expiry: LocationExpiry = .oneHour,
        coupleSpaceID: String
    ) {
        self.userRecordName = userRecordName
        self.isSharingEnabled = isSharingEnabled
        self.accuracyModeRaw = accuracyMode.rawValue
        self.expiryRaw = expiry.rawValue
        self.coupleSpaceID = coupleSpaceID
    }
}
