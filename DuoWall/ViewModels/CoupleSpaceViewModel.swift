import Foundation
import SwiftData
import CloudKit

@MainActor
final class CoupleSpaceViewModel: ObservableObject {
    @Published var coupleSpace: CoupleSpace?
    @Published var myProfile: PersonProfile?
    @Published var partnerProfile: PersonProfile?
    @Published var isLoading = false
    @Published var error: String?
    @Published var shareURL: URL?
    @Published var isConnected = false

    private let cloudKitManager = CloudKitManager.shared
    private var modelContext: ModelContext?

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func loadCoupleSpace() async {
        isLoading = true
        error = nil

        guard let context = modelContext else {
            error = "Database not available"
            isLoading = false
            return
        }

        // Check local first
        let descriptor = FetchDescriptor<CoupleSpace>()
        if let spaces = try? context.fetch(descriptor), let space = spaces.first {
            coupleSpace = space
            isConnected = space.isConnected
        }

        // Sync with CloudKit
        do {
            if let cloudRecord = try await cloudKitManager.fetchCoupleSpace() {
                if coupleSpace == nil {
                    let space = CoupleSpace(
                        id: cloudRecord["id"] as? String ?? UUID().uuidString,
                        ownerUserRecordName: cloudRecord["ownerUserRecordName"] as? String ?? "",
                        partnerUserRecordName: cloudRecord["partnerUserRecordName"] as? String,
                        isConnected: cloudRecord["isConnected"] as? Bool ?? false,
                        cloudKitRecordID: cloudRecord.recordID.recordName
                    )
                    context.insert(space)
                    try context.save()
                    coupleSpace = space
                }
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func createCoupleSpace() async {
        isLoading = true
        error = nil

        guard let context = modelContext,
              let userRecordName = cloudKitManager.userRecordName else {
            error = "Please sign in to iCloud"
            isLoading = false
            return
        }

        do {
            let cloudRecord = try await cloudKitManager.createCoupleSpace()

            let space = CoupleSpace(
                id: cloudRecord["id"] as? String ?? UUID().uuidString,
                ownerUserRecordName: userRecordName,
                cloudKitRecordID: cloudRecord.recordID.recordName
            )

            context.insert(space)

            // Create my profile
            let profile = PersonProfile(
                userRecordName: userRecordName,
                displayName: "Me",
                dietRestrictions: .defaultRestrictions,
                coupleSpaceID: space.id
            )
            context.insert(profile)

            try context.save()

            coupleSpace = space
            myProfile = profile

        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func createShareLink() async -> CKShare? {
        guard let space = coupleSpace,
              let recordID = space.cloudKitRecordID else {
            error = "No Couple Space to share"
            return nil
        }

        isLoading = true

        do {
            let container = CKContainer(identifier: "iCloud.com.yourteam.DuoWall")
            let recordIDObj = CKRecord.ID(recordName: recordID)
            let record = try await container.privateCloudDatabase.record(for: recordIDObj)
            let share = try await cloudKitManager.createShare(for: record)

            if let url = share.url {
                shareURL = url
                space.shareURL = url.absoluteString
                try modelContext?.save()
            }

            isLoading = false
            return share
        } catch {
            self.error = error.localizedDescription
            isLoading = false
            return nil
        }
    }

    func updateProfile(_ profile: PersonProfile) {
        guard let context = modelContext else { return }

        profile.updatedAt = Date()
        try? context.save()

        if profile.userRecordName == cloudKitManager.userRecordName {
            myProfile = profile
        } else {
            partnerProfile = profile
        }
    }
}
