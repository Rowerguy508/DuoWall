import Foundation
import SwiftData

// MARK: - Diet Restriction Checker

struct DietRestrictionChecker {
    static let commonRestrictions: [String: [String]] = [
        // Allergies
        "fish": ["fish", "salmon", "tuna", "cod", "tilapia", "halibut", "anchovy", "sardine", "mackerel", "trout"],
        "shellfish": ["shellfish", "shrimp", "crab", "lobster", "clam", "mussel", "oyster", "scallop", "crawfish", "prawn"],

        // Dislikes
        "mushrooms": ["mushroom", "mushrooms", "shiitake", "portobello", "cremini", "chanterelle", "truffle"],

        // Avoid
        "coconut": ["coconut", "coconut milk", "coconut oil", "coconut cream", "coconut flour"],
        "nuts": ["almond", "almonds", "walnut", "walnuts", "cashew", "cashews", "pecan", "pecans",
                 "pistachio", "pistachios", "macadamia", "hazelnut", "hazelnuts", "brazil nut", "pine nut", "pine nuts"],
        "wheat": ["wheat", "flour", "bread", "pasta", "noodles", "croutons", "breadcrumbs", "tortilla", "pita"],
        "red meat": ["beef", "steak", "ground beef", "lamb", "pork", "bacon", "ham", "sausage", "veal", "brisket"]
    ]

    static func checkIngredients(_ ingredients: [String], against restrictions: DietRestriction) -> [RestrictionWarning] {
        var warnings: [RestrictionWarning] = []

        let ingredientsLower = ingredients.map { $0.lowercased() }

        // Check allergies
        for allergy in restrictions.allergies {
            let relatedTerms = commonRestrictions[allergy.lowercased()] ?? [allergy.lowercased()]
            for ingredient in ingredientsLower {
                for term in relatedTerms {
                    if ingredient.contains(term) {
                        warnings.append(RestrictionWarning(
                            type: .allergy,
                            ingredient: ingredient,
                            restriction: allergy,
                            severity: .high
                        ))
                    }
                }
            }
        }

        // Check dislikes
        for dislike in restrictions.dislikes {
            let relatedTerms = commonRestrictions[dislike.lowercased()] ?? [dislike.lowercased()]
            for ingredient in ingredientsLower {
                for term in relatedTerms {
                    if ingredient.contains(term) {
                        warnings.append(RestrictionWarning(
                            type: .dislike,
                            ingredient: ingredient,
                            restriction: dislike,
                            severity: .medium
                        ))
                    }
                }
            }
        }

        // Check avoid items
        for avoidItem in restrictions.avoid {
            let relatedTerms = commonRestrictions[avoidItem.lowercased()] ?? [avoidItem.lowercased()]
            for ingredient in ingredientsLower {
                for term in relatedTerms {
                    if ingredient.contains(term) {
                        // Special case: peanuts are OK
                        if term.contains("peanut") {
                            continue
                        }
                        warnings.append(RestrictionWarning(
                            type: .avoid,
                            ingredient: ingredient,
                            restriction: avoidItem,
                            severity: .low
                        ))
                    }
                }
            }
        }

        return warnings
    }

    static func checkForBothPartners(
        ingredients: [String],
        myRestrictions: DietRestriction,
        partnerRestrictions: DietRestriction?
    ) -> CombinedWarnings {
        let myWarnings = checkIngredients(ingredients, against: myRestrictions)
        let partnerWarnings = partnerRestrictions.map { checkIngredients(ingredients, against: $0) } ?? []

        return CombinedWarnings(
            myWarnings: myWarnings,
            partnerWarnings: partnerWarnings
        )
    }
}

struct RestrictionWarning: Identifiable, Equatable {
    let id = UUID()
    let type: RestrictionType
    let ingredient: String
    let restriction: String
    let severity: Severity

    enum RestrictionType: String {
        case allergy = "Allergy"
        case dislike = "Dislike"
        case avoid = "Avoid"
    }

    enum Severity {
        case high
        case medium
        case low

        var color: String {
            switch self {
            case .high: return "red"
            case .medium: return "orange"
            case .low: return "yellow"
            }
        }

        var icon: String {
            switch self {
            case .high: return "exclamationmark.triangle.fill"
            case .medium: return "exclamationmark.circle.fill"
            case .low: return "info.circle.fill"
            }
        }
    }
}

struct CombinedWarnings {
    let myWarnings: [RestrictionWarning]
    let partnerWarnings: [RestrictionWarning]

    var hasWarnings: Bool {
        !myWarnings.isEmpty || !partnerWarnings.isEmpty
    }

    var allWarnings: [RestrictionWarning] {
        myWarnings + partnerWarnings
    }

    var highSeverityCount: Int {
        allWarnings.filter { $0.severity == .high }.count
    }
}

// MARK: - Grocery List Generator

struct GroceryListGenerator {
    static func generateFromMeals(_ meals: [MealEntry], existingItems: [GroceryItem]) -> [GroceryItem] {
        var itemMap: [String: GroceryItem] = [:]

        // Add existing unchecked items
        for item in existingItems where !item.isChecked {
            let key = "\(item.name.lowercased())-\(item.storeRaw)"
            itemMap[key] = item
        }

        // Process meal ingredients
        for meal in meals {
            for ingredient in meal.ingredients {
                let parsed = parseIngredient(ingredient)
                let key = "\(parsed.name.lowercased())-\(meal.storeRaw)"

                if let existing = itemMap[key] {
                    // Merge quantities
                    existing.quantity = mergeQuantities(existing.quantity, parsed.quantity)
                } else {
                    let newItem = GroceryItem(
                        name: parsed.name,
                        quantity: parsed.quantity,
                        category: categorizeIngredient(parsed.name),
                        store: meal.store,
                        ownerUserRecordName: meal.ownerUserRecordName,
                        coupleSpaceID: meal.coupleSpaceID
                    )
                    itemMap[key] = newItem
                }
            }
        }

        return Array(itemMap.values).sorted { $0.categoryRaw < $1.categoryRaw }
    }

    private static func parseIngredient(_ ingredient: String) -> (name: String, quantity: String) {
        // Try to extract quantity from beginning of string
        let pattern = #"^(\d+(?:\.\d+)?(?:\s*(?:cup|cups|tbsp|tsp|oz|lb|lbs|g|kg|ml|l|piece|pieces|bunch|bunches|can|cans))?)\s+(.+)$"#

        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: ingredient, range: NSRange(ingredient.startIndex..., in: ingredient)) {
            let quantityRange = Range(match.range(at: 1), in: ingredient)!
            let nameRange = Range(match.range(at: 2), in: ingredient)!
            return (String(ingredient[nameRange]).capitalized, String(ingredient[quantityRange]))
        }

        // No quantity found, return whole string as name
        return (ingredient.capitalized, "1")
    }

    private static func mergeQuantities(_ q1: String, _ q2: String) -> String {
        // Simple merge: try to add numeric quantities
        if let n1 = Double(q1.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()),
           let n2 = Double(q2.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()) {
            let total = Int(n1 + n2)
            return "\(total)"
        }
        return "\(q1) + \(q2)"
    }

    private static func categorizeIngredient(_ name: String) -> GroceryCategory {
        let nameLower = name.lowercased()

        let categoryKeywords: [GroceryCategory: [String]] = [
            .produce: ["apple", "banana", "orange", "lettuce", "tomato", "onion", "garlic", "carrot",
                      "broccoli", "spinach", "pepper", "cucumber", "celery", "potato", "avocado",
                      "lemon", "lime", "berry", "grape", "melon", "fruit", "vegetable", "herb", "basil", "cilantro"],
            .dairy: ["milk", "cheese", "yogurt", "butter", "cream", "egg", "eggs", "sour cream"],
            .meat: ["chicken", "beef", "pork", "turkey", "lamb", "bacon", "sausage", "ground"],
            .frozen: ["frozen", "ice cream", "popsicle"],
            .pantry: ["rice", "pasta", "oil", "vinegar", "sauce", "spice", "flour", "sugar", "salt",
                     "pepper", "can", "canned", "broth", "stock"],
            .snacks: ["chip", "cracker", "cookie", "candy", "popcorn", "pretzel", "nut"],
            .beverages: ["water", "juice", "soda", "coffee", "tea", "wine", "beer"],
            .bakery: ["bread", "bagel", "muffin", "croissant", "roll", "bun", "tortilla"]
        ]

        for (category, keywords) in categoryKeywords {
            for keyword in keywords {
                if nameLower.contains(keyword) {
                    return category
                }
            }
        }

        return .other
    }
}

// MARK: - Recurrence Calculator

struct RecurrenceCalculator {
    static func nextDueDate(from currentDue: Date?, rule: RecurrenceRule, customDays: Int? = nil) -> Date? {
        let baseDate = currentDue ?? Date()
        let calendar = Calendar.current

        switch rule {
        case .none:
            return nil
        case .daily:
            return calendar.date(byAdding: .day, value: 1, to: baseDate)
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: baseDate)
        case .biweekly:
            return calendar.date(byAdding: .weekOfYear, value: 2, to: baseDate)
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: baseDate)
        case .custom:
            let days = customDays ?? 7
            return calendar.date(byAdding: .day, value: days, to: baseDate)
        }
    }

    static func completeRecurringTask(_ task: TaskItem) -> TaskItem? {
        guard task.recurrenceRule != .none else { return nil }

        let newTask = TaskItem(
            title: task.title,
            notes: task.notes,
            dueDate: nextDueDate(from: task.dueDate, rule: task.recurrenceRule, customDays: task.customRecurrenceDays),
            isComplete: false,
            recurrenceRule: task.recurrenceRule,
            customRecurrenceDays: task.customRecurrenceDays,
            assignee: task.assignee,
            visibility: task.visibility,
            ownerUserRecordName: task.ownerUserRecordName,
            coupleSpaceID: task.coupleSpaceID
        )

        return newTask
    }
}

// MARK: - Date Helpers

extension Date {
    var startOfDay: Date {
        Calendar.current.startOfDay(for: self)
    }

    var endOfDay: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)!.addingTimeInterval(-1)
    }

    var startOfWeek: Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self)
        return calendar.date(from: components)!
    }

    var endOfWeek: Date {
        Calendar.current.date(byAdding: .day, value: 6, to: startOfWeek)!.endOfDay
    }

    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }

    func isSameWeek(as other: Date) -> Bool {
        Calendar.current.isDate(self, equalTo: other, toGranularity: .weekOfYear)
    }

    var weekdayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: self)
    }

    var shortWeekdayName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: self)
    }

    var monthDayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }

    var relativeString: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) {
            return "Today"
        } else if calendar.isDateInTomorrow(self) {
            return "Tomorrow"
        } else if calendar.isDateInYesterday(self) {
            return "Yesterday"
        } else {
            return monthDayString
        }
    }
}

// MARK: - Currency Formatter

extension Double {
    var currencyString: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: self)) ?? "$\(self)"
    }
}
