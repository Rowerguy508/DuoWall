import SwiftUI
import SwiftData
import CloudKit

@main
struct DuoWallApp: App {
    let modelContainer: ModelContainer

    @StateObject private var cloudKitManager = CloudKitManager.shared
    @StateObject private var locationManager = LocationManager.shared
    @StateObject private var appState = AppState()

    init() {
        do {
            let schema = Schema([
                CoupleSpace.self,
                PersonProfile.self,
                MealEntry.self,
                Recipe.self,
                GroceryItem.self,
                TaskItem.self,
                BudgetGoal.self,
                BudgetTransaction.self,
                LocationStatus.self
            ])

            let modelConfiguration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none // We handle CloudKit sync manually
            )

            modelContainer = try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(cloudKitManager)
                .environmentObject(locationManager)
                .environmentObject(appState)
                .modelContainer(modelContainer)
                .task {
                    await cloudKitManager.checkAccountStatus()
                }
                .onOpenURL { url in
                    handleShareURL(url)
                }
        }
    }

    private func handleShareURL(_ url: URL) {
        // Handle CKShare URL
        let operation = CKFetchShareMetadataOperation(shareURLs: [url])
        operation.perShareMetadataResultBlock = { _, result in
            switch result {
            case .success(let metadata):
                Task {
                    do {
                        try await cloudKitManager.acceptShare(metadata: metadata)
                        await MainActor.run {
                            appState.showShareAcceptedAlert = true
                        }
                    } catch {
                        print("Failed to accept share: \(error)")
                    }
                }
            case .failure(let error):
                print("Failed to fetch share metadata: \(error)")
            }
        }

        CKContainer(identifier: "iCloud.com.yourteam.DuoWall").add(operation)
    }
}

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @Published var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        }
    }

    @Published var coupleSpaceID: String? {
        didSet {
            UserDefaults.standard.set(coupleSpaceID, forKey: "coupleSpaceID")
        }
    }

    @Published var currentUserRecordName: String? {
        didSet {
            UserDefaults.standard.set(currentUserRecordName, forKey: "currentUserRecordName")
        }
    }

    @Published var showShareAcceptedAlert = false
    @Published var toastMessage: String?
    @Published var showToast = false

    init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        self.coupleSpaceID = UserDefaults.standard.string(forKey: "coupleSpaceID")
        self.currentUserRecordName = UserDefaults.standard.string(forKey: "currentUserRecordName")
    }

    func showToast(_ message: String) {
        toastMessage = message
        withAnimation(.spring(response: 0.3)) {
            showToast = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation(.spring(response: 0.3)) {
                self.showToast = false
            }
        }
    }

    func reset() {
        hasCompletedOnboarding = false
        coupleSpaceID = nil
        currentUserRecordName = nil
    }
}
