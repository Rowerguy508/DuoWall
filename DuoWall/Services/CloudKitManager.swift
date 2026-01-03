import Foundation
import CloudKit
import SwiftData

// MARK: - CloudKit Manager
@MainActor
final class CloudKitManager: ObservableObject {
    static let shared = CloudKitManager()

    private let container: CKContainer
    private let privateDatabase: CKDatabase
    private let sharedDatabase: CKDatabase

    @Published var isSignedIn: Bool = false
    @Published var userRecordID: CKRecord.ID?
    @Published var userRecordName: String?
    @Published var accountStatus: CKAccountStatus = .couldNotDetermine
    @Published var syncStatus: SyncStatus = .idle
    @Published var lastError: CloudKitError?

    enum SyncStatus: Equatable {
        case idle
        case syncing
        case synced
        case error(String)
    }

    init() {
        self.container = CKContainer(identifier: "iCloud.com.yourteam.DuoWall")
        self.privateDatabase = container.privateCloudDatabase
        self.sharedDatabase = container.sharedCloudDatabase
    }

    // MARK: - Account Status

    func checkAccountStatus() async {
        do {
            let status = try await container.accountStatus()
            self.accountStatus = status
            self.isSignedIn = (status == .available)

            if status == .available {
                await fetchUserRecordID()
            }
        } catch {
            self.lastError = .accountStatusFailed(error.localizedDescription)
            self.isSignedIn = false
        }
    }

    private func fetchUserRecordID() async {
        do {
            let recordID = try await container.userRecordID()
            self.userRecordID = recordID
            self.userRecordName = recordID.recordName
        } catch {
            self.lastError = .userRecordFetchFailed(error.localizedDescription)
        }
    }

    // MARK: - CoupleSpace Operations

    func createCoupleSpace() async throws -> CKRecord {
        guard let userRecordName = userRecordName else {
            throw CloudKitError.notSignedIn
        }

        let record = CKRecord(recordType: "CoupleSpace")
        record["id"] = UUID().uuidString
        record["createdAt"] = Date()
        record["ownerUserRecordName"] = userRecordName
        record["isConnected"] = false

        syncStatus = .syncing

        do {
            let savedRecord = try await privateDatabase.save(record)
            syncStatus = .synced
            return savedRecord
        } catch {
            syncStatus = .error(error.localizedDescription)
            throw CloudKitError.saveFailed(error.localizedDescription)
        }
    }

    func fetchCoupleSpace() async throws -> CKRecord? {
        guard let userRecordName = userRecordName else {
            throw CloudKitError.notSignedIn
        }

        let predicate = NSPredicate(format: "ownerUserRecordName == %@", userRecordName)
        let query = CKQuery(recordType: "CoupleSpace", predicate: predicate)

        syncStatus = .syncing

        do {
            let (results, _) = try await privateDatabase.records(matching: query)
            syncStatus = .synced

            for (_, result) in results {
                if case .success(let record) = result {
                    return record
                }
            }
            return nil
        } catch {
            syncStatus = .error(error.localizedDescription)
            throw CloudKitError.fetchFailed(error.localizedDescription)
        }
    }

    // MARK: - Sharing (CKShare)

    func createShare(for coupleSpaceRecord: CKRecord) async throws -> CKShare {
        let share = CKShare(rootRecord: coupleSpaceRecord)
        share[CKShare.SystemFieldKey.title] = "DuoWall Couple Space"
        share.publicPermission = .none

        let operation = CKModifyRecordsOperation(
            recordsToSave: [coupleSpaceRecord, share],
            recordIDsToDelete: nil
        )

        return try await withCheckedThrowingContinuation { continuation in
            operation.modifyRecordsResultBlock = { result in
                switch result {
                case .success:
                    continuation.resume(returning: share)
                case .failure(let error):
                    continuation.resume(throwing: CloudKitError.shareFailed(error.localizedDescription))
                }
            }
            privateDatabase.add(operation)
        }
    }

    func acceptShare(metadata: CKShare.Metadata) async throws {
        try await container.accept(metadata)
    }

    // MARK: - Generic CRUD Operations

    func save(record: CKRecord, to database: DatabaseType = .private) async throws -> CKRecord {
        syncStatus = .syncing

        let db = database == .private ? privateDatabase : sharedDatabase

        do {
            let savedRecord = try await db.save(record)
            syncStatus = .synced
            return savedRecord
        } catch {
            syncStatus = .error(error.localizedDescription)
            throw CloudKitError.saveFailed(error.localizedDescription)
        }
    }

    func fetch(recordType: String, predicate: NSPredicate, from database: DatabaseType = .private) async throws -> [CKRecord] {
        syncStatus = .syncing

        let db = database == .private ? privateDatabase : sharedDatabase
        let query = CKQuery(recordType: recordType, predicate: predicate)

        do {
            let (results, _) = try await db.records(matching: query)
            syncStatus = .synced

            return results.compactMap { _, result in
                if case .success(let record) = result {
                    return record
                }
                return nil
            }
        } catch {
            syncStatus = .error(error.localizedDescription)
            throw CloudKitError.fetchFailed(error.localizedDescription)
        }
    }

    func delete(recordID: CKRecord.ID, from database: DatabaseType = .private) async throws {
        syncStatus = .syncing

        let db = database == .private ? privateDatabase : sharedDatabase

        do {
            try await db.deleteRecord(withID: recordID)
            syncStatus = .synced
        } catch {
            syncStatus = .error(error.localizedDescription)
            throw CloudKitError.deleteFailed(error.localizedDescription)
        }
    }

    // MARK: - Subscriptions

    func setupSubscriptions() async throws {
        let recordTypes = [
            "CoupleSpace", "MealEntry", "GroceryItem",
            "TaskItem", "BudgetGoal", "BudgetTransaction", "LocationStatus"
        ]

        for recordType in recordTypes {
            let subscription = CKQuerySubscription(
                recordType: recordType,
                predicate: NSPredicate(value: true),
                subscriptionID: "\(recordType)-changes",
                options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion]
            )

            let notificationInfo = CKSubscription.NotificationInfo()
            notificationInfo.shouldSendContentAvailable = true
            subscription.notificationInfo = notificationInfo

            do {
                try await privateDatabase.save(subscription)
            } catch let error as CKError where error.code == .serverRejectedRequest {
                // Subscription might already exist
            }
        }
    }

    enum DatabaseType {
        case `private`
        case shared
    }
}

// MARK: - CloudKit Errors

enum CloudKitError: LocalizedError {
    case notSignedIn
    case accountStatusFailed(String)
    case userRecordFetchFailed(String)
    case saveFailed(String)
    case fetchFailed(String)
    case deleteFailed(String)
    case shareFailed(String)
    case shareAcceptFailed(String)

    var errorDescription: String? {
        switch self {
        case .notSignedIn:
            return "Please sign in to iCloud in Settings to use DuoWall."
        case .accountStatusFailed(let msg):
            return "Could not check iCloud status: \(msg)"
        case .userRecordFetchFailed(let msg):
            return "Could not fetch user info: \(msg)"
        case .saveFailed(let msg):
            return "Could not save data: \(msg)"
        case .fetchFailed(let msg):
            return "Could not fetch data: \(msg)"
        case .deleteFailed(let msg):
            return "Could not delete data: \(msg)"
        case .shareFailed(let msg):
            return "Could not create share: \(msg)"
        case .shareAcceptFailed(let msg):
            return "Could not accept share invitation: \(msg)"
        }
    }
}

// MARK: - CloudKit Record Helpers

extension CKRecord {
    func toMealEntry(coupleSpaceID: String) -> MealEntry {
        MealEntry(
            id: self["id"] as? String ?? UUID().uuidString,
            date: self["date"] as? Date ?? Date(),
            mealType: MealType(rawValue: self["mealType"] as? String ?? "dinner") ?? .dinner,
            title: self["title"] as? String ?? "",
            notes: self["notes"] as? String ?? "",
            servings: self["servings"] as? Int ?? 2,
            nutrition: NutritionInfo(
                calories: self["calories"] as? Int,
                protein: self["protein"] as? Int,
                carbs: self["carbs"] as? Int,
                fat: self["fat"] as? Int
            ),
            tags: (self["tags"] as? [String]) ?? [],
            ingredients: (self["ingredients"] as? [String]) ?? [],
            steps: (self["steps"] as? [String]) ?? [],
            store: GroceryStore(rawValue: self["store"] as? String ?? "any") ?? .any,
            visibility: Visibility(rawValue: self["visibility"] as? String ?? "public") ?? .publicVisible,
            ownerUserRecordName: self["ownerUserRecordName"] as? String ?? "",
            coupleSpaceID: coupleSpaceID
        )
    }

    func toTaskItem(coupleSpaceID: String) -> TaskItem {
        TaskItem(
            id: self["id"] as? String ?? UUID().uuidString,
            title: self["title"] as? String ?? "",
            notes: self["notes"] as? String ?? "",
            dueDate: self["dueDate"] as? Date,
            isComplete: self["isComplete"] as? Bool ?? false,
            recurrenceRule: RecurrenceRule(rawValue: self["recurrenceRule"] as? String ?? "none") ?? .none,
            customRecurrenceDays: self["customRecurrenceDays"] as? Int,
            assignee: TaskAssignee(rawValue: self["assignee"] as? String ?? "both") ?? .both,
            visibility: Visibility(rawValue: self["visibility"] as? String ?? "public") ?? .publicVisible,
            ownerUserRecordName: self["ownerUserRecordName"] as? String ?? "",
            coupleSpaceID: coupleSpaceID
        )
    }

    func toGroceryItem(coupleSpaceID: String) -> GroceryItem {
        GroceryItem(
            id: self["id"] as? String ?? UUID().uuidString,
            name: self["name"] as? String ?? "",
            quantity: self["quantity"] as? String ?? "1",
            category: GroceryCategory(rawValue: self["category"] as? String ?? "other") ?? .other,
            store: GroceryStore(rawValue: self["store"] as? String ?? "any") ?? .any,
            isChecked: self["isChecked"] as? Bool ?? false,
            visibility: Visibility(rawValue: self["visibility"] as? String ?? "public") ?? .publicVisible,
            ownerUserRecordName: self["ownerUserRecordName"] as? String ?? "",
            coupleSpaceID: coupleSpaceID
        )
    }

    func toBudgetGoal(coupleSpaceID: String) -> BudgetGoal {
        BudgetGoal(
            id: self["id"] as? String ?? UUID().uuidString,
            title: self["title"] as? String ?? "",
            notes: self["notes"] as? String ?? "",
            targetAmount: self["targetAmount"] as? Double ?? 0,
            targetDate: self["targetDate"] as? Date,
            visibility: Visibility(rawValue: self["visibility"] as? String ?? "public") ?? .publicVisible,
            ownerUserRecordName: self["ownerUserRecordName"] as? String ?? "",
            coupleSpaceID: coupleSpaceID
        )
    }

    func toBudgetTransaction(coupleSpaceID: String) -> BudgetTransaction {
        BudgetTransaction(
            id: self["id"] as? String ?? UUID().uuidString,
            goalID: self["goalID"] as? String ?? "",
            transactionType: BudgetTransactionType(rawValue: self["transactionType"] as? String ?? "contribution") ?? .contribution,
            amount: self["amount"] as? Double ?? 0,
            date: self["date"] as? Date ?? Date(),
            note: self["note"] as? String ?? "",
            category: self["category"] as? String ?? "",
            visibility: Visibility(rawValue: self["visibility"] as? String ?? "public") ?? .publicVisible,
            ownerUserRecordName: self["ownerUserRecordName"] as? String ?? "",
            coupleSpaceID: coupleSpaceID
        )
    }

    func toLocationStatus(coupleSpaceID: String) -> LocationStatus {
        let status = LocationStatus(
            userRecordName: self["userRecordName"] as? String ?? "",
            isSharingEnabled: self["isSharingEnabled"] as? Bool ?? false,
            accuracyMode: LocationAccuracyMode(rawValue: self["accuracyMode"] as? String ?? "approximate") ?? .approximate,
            expiry: LocationExpiry(rawValue: self["expiry"] as? String ?? "1hour") ?? .oneHour,
            coupleSpaceID: coupleSpaceID
        )
        status.expiresAt = self["expiresAt"] as? Date
        status.lastLatitude = self["lastLatitude"] as? Double
        status.lastLongitude = self["lastLongitude"] as? Double
        status.lastUpdatedAt = self["lastUpdatedAt"] as? Date
        return status
    }
}

// MARK: - CKRecord Conversion from Models

extension MealEntry {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "MealEntry")
        record["id"] = id
        record["date"] = date
        record["mealType"] = mealTypeRaw
        record["title"] = title
        record["notes"] = notes
        record["servings"] = servings
        record["calories"] = calories
        record["protein"] = protein
        record["carbs"] = carbs
        record["fat"] = fat
        record["tags"] = tags
        record["ingredients"] = ingredients
        record["steps"] = steps
        record["store"] = storeRaw
        record["visibility"] = visibilityRaw
        record["ownerUserRecordName"] = ownerUserRecordName
        record["coupleSpaceID"] = coupleSpaceID
        record["createdAt"] = createdAt
        record["updatedAt"] = updatedAt
        return record
    }
}

extension TaskItem {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "TaskItem")
        record["id"] = id
        record["title"] = title
        record["notes"] = notes
        record["dueDate"] = dueDate
        record["isComplete"] = isComplete
        record["recurrenceRule"] = recurrenceRuleRaw
        record["customRecurrenceDays"] = customRecurrenceDays
        record["assignee"] = assigneeRaw
        record["visibility"] = visibilityRaw
        record["ownerUserRecordName"] = ownerUserRecordName
        record["coupleSpaceID"] = coupleSpaceID
        record["createdAt"] = createdAt
        record["updatedAt"] = updatedAt
        return record
    }
}

extension GroceryItem {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "GroceryItem")
        record["id"] = id
        record["name"] = name
        record["quantity"] = quantity
        record["category"] = categoryRaw
        record["store"] = storeRaw
        record["isChecked"] = isChecked
        record["visibility"] = visibilityRaw
        record["ownerUserRecordName"] = ownerUserRecordName
        record["coupleSpaceID"] = coupleSpaceID
        record["updatedAt"] = updatedAt
        return record
    }
}

extension BudgetGoal {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "BudgetGoal")
        record["id"] = id
        record["title"] = title
        record["notes"] = notes
        record["targetAmount"] = targetAmount
        record["targetDate"] = targetDate
        record["visibility"] = visibilityRaw
        record["ownerUserRecordName"] = ownerUserRecordName
        record["coupleSpaceID"] = coupleSpaceID
        record["createdAt"] = createdAt
        record["updatedAt"] = updatedAt
        return record
    }
}

extension BudgetTransaction {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "BudgetTransaction")
        record["id"] = id
        record["goalID"] = goalID
        record["transactionType"] = transactionTypeRaw
        record["amount"] = amount
        record["date"] = date
        record["note"] = note
        record["category"] = category
        record["visibility"] = visibilityRaw
        record["ownerUserRecordName"] = ownerUserRecordName
        record["coupleSpaceID"] = coupleSpaceID
        return record
    }
}

extension LocationStatus {
    func toCKRecord() -> CKRecord {
        let record = CKRecord(recordType: "LocationStatus")
        record["userRecordName"] = userRecordName
        record["isSharingEnabled"] = isSharingEnabled
        record["accuracyMode"] = accuracyModeRaw
        record["expiry"] = expiryRaw
        record["expiresAt"] = expiresAt
        record["lastLatitude"] = lastLatitude
        record["lastLongitude"] = lastLongitude
        record["lastUpdatedAt"] = lastUpdatedAt
        record["coupleSpaceID"] = coupleSpaceID
        return record
    }
}
