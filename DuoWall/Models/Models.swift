import Foundation
import CloudKit
import SwiftData

// MARK: - Visibility Enum
enum Visibility: String, Codable, CaseIterable {
    case publicVisible = "public"
    case privateVisible = "private"

    var displayName: String {
        switch self {
        case .publicVisible: return "Shared"
        case .privateVisible: return "Private"
        }
    }

    var icon: String {
        switch self {
        case .publicVisible: return "person.2.fill"
        case .privateVisible: return "lock.fill"
        }
    }
}

// MARK: - Meal Type Enum
enum MealType: String, Codable, CaseIterable {
    case breakfast = "breakfast"
    case lunch = "lunch"
    case dinner = "dinner"

    var displayName: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        }
    }

    var icon: String {
        switch self {
        case .breakfast: return "sun.horizon.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.stars.fill"
        }
    }
}

// MARK: - Grocery Category Enum
enum GroceryCategory: String, Codable, CaseIterable {
    case produce = "produce"
    case dairy = "dairy"
    case pantry = "pantry"
    case meat = "meat"
    case frozen = "frozen"
    case snacks = "snacks"
    case beverages = "beverages"
    case bakery = "bakery"
    case other = "other"

    var displayName: String {
        switch self {
        case .produce: return "Produce"
        case .dairy: return "Dairy"
        case .pantry: return "Pantry"
        case .meat: return "Meat & Seafood"
        case .frozen: return "Frozen"
        case .snacks: return "Snacks"
        case .beverages: return "Beverages"
        case .bakery: return "Bakery"
        case .other: return "Other"
        }
    }

    var icon: String {
        switch self {
        case .produce: return "leaf.fill"
        case .dairy: return "drop.fill"
        case .pantry: return "cabinet.fill"
        case .meat: return "fork.knife"
        case .frozen: return "snowflake"
        case .snacks: return "popcorn.fill"
        case .beverages: return "cup.and.saucer.fill"
        case .bakery: return "birthday.cake.fill"
        case .other: return "cart.fill"
        }
    }
}

// MARK: - Store Enum
enum GroceryStore: String, Codable, CaseIterable {
    case any = "any"
    case wholefoods = "wholefoods"
    case traderjoes = "traderjoes"
    case costco = "costco"
    case safeway = "safeway"
    case target = "target"

    var displayName: String {
        switch self {
        case .any: return "Any Store"
        case .wholefoods: return "Whole Foods"
        case .traderjoes: return "Trader Joe's"
        case .costco: return "Costco"
        case .safeway: return "Safeway"
        case .target: return "Target"
        }
    }
}

// MARK: - Task Assignee Enum
enum TaskAssignee: String, Codable, CaseIterable {
    case me = "me"
    case partner = "partner"
    case both = "both"

    var displayName: String {
        switch self {
        case .me: return "Me"
        case .partner: return "Partner"
        case .both: return "Both"
        }
    }

    var icon: String {
        switch self {
        case .me: return "person.fill"
        case .partner: return "heart.fill"
        case .both: return "person.2.fill"
        }
    }
}

// MARK: - Recurrence Rule Enum
enum RecurrenceRule: String, Codable, CaseIterable {
    case none = "none"
    case daily = "daily"
    case weekly = "weekly"
    case biweekly = "biweekly"
    case monthly = "monthly"
    case custom = "custom"

    var displayName: String {
        switch self {
        case .none: return "No Repeat"
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 Weeks"
        case .monthly: return "Monthly"
        case .custom: return "Custom"
        }
    }
}

// MARK: - Budget Transaction Type Enum
enum BudgetTransactionType: String, Codable, CaseIterable {
    case contribution = "contribution"
    case expense = "expense"

    var displayName: String {
        switch self {
        case .contribution: return "Contribution"
        case .expense: return "Expense"
        }
    }

    var icon: String {
        switch self {
        case .contribution: return "plus.circle.fill"
        case .expense: return "minus.circle.fill"
        }
    }
}

// MARK: - Location Accuracy Mode Enum
enum LocationAccuracyMode: String, Codable, CaseIterable {
    case precise = "precise"
    case approximate = "approximate"

    var displayName: String {
        switch self {
        case .precise: return "Precise"
        case .approximate: return "Approximate"
        }
    }
}

// MARK: - Location Expiry Enum
enum LocationExpiry: String, Codable, CaseIterable {
    case oneHour = "1hour"
    case eightHours = "8hours"
    case untilOff = "untilOff"

    var displayName: String {
        switch self {
        case .oneHour: return "1 Hour"
        case .eightHours: return "8 Hours"
        case .untilOff: return "Until Turned Off"
        }
    }

    var duration: TimeInterval? {
        switch self {
        case .oneHour: return 3600
        case .eightHours: return 28800
        case .untilOff: return nil
        }
    }
}

// MARK: - Diet Restriction
struct DietRestriction: Codable, Equatable, Hashable {
    var allergies: [String]
    var dislikes: [String]
    var avoid: [String]
    var notes: String

    static let empty = DietRestriction(allergies: [], dislikes: [], avoid: [], notes: "")

    // Default restrictions from requirements
    static let defaultRestrictions = DietRestriction(
        allergies: ["fish", "shellfish"],
        dislikes: ["mushrooms"],
        avoid: ["coconut", "most nuts except peanuts", "wheat/bread (limit)", "red meat (very little)"],
        notes: "Peanuts are OK"
    )
}

// MARK: - Nutrition Info
struct NutritionInfo: Codable, Equatable {
    var calories: Int?
    var protein: Int? // grams
    var carbs: Int? // grams
    var fat: Int? // grams

    static let empty = NutritionInfo(calories: nil, protein: nil, carbs: nil, fat: nil)
}

// MARK: - Macro Targets
struct MacroTargets: Codable, Equatable {
    var dailyCalories: Int
    var proteinGrams: Int
    var carbsGrams: Int
    var fatGrams: Int

    static let defaultTargets = MacroTargets(
        dailyCalories: 2000,
        proteinGrams: 150,
        carbsGrams: 200,
        fatGrams: 65
    )
}
