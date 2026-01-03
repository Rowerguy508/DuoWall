import SwiftUI
import CloudKit

struct OnboardingView: View {
    @EnvironmentObject private var cloudKitManager: CloudKitManager
    @EnvironmentObject private var appState: AppState
    @StateObject private var viewModel = CoupleSpaceViewModel()
    @Environment(\.modelContext) private var modelContext

    @State private var currentStep = 0
    @State private var showShareSheet = false
    @State private var shareToPresent: CKShare?

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [
                    Color(red: 0.98, green: 0.94, blue: 0.96),
                    Color(red: 0.94, green: 0.96, blue: 0.98)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress indicator
                HStack(spacing: 8) {
                    ForEach(0..<3) { index in
                        Capsule()
                            .fill(index <= currentStep ? AppColors.primary : Color.gray.opacity(0.3))
                            .frame(width: index == currentStep ? 24 : 8, height: 8)
                            .animation(.spring(response: 0.3), value: currentStep)
                    }
                }
                .padding(.top, 60)

                Spacer()

                // Content
                TabView(selection: $currentStep) {
                    WelcomeStep()
                        .tag(0)

                    iCloudStep()
                        .tag(1)

                    CreateSpaceStep(
                        viewModel: viewModel,
                        showShareSheet: $showShareSheet,
                        shareToPresent: $shareToPresent
                    )
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentStep)

                Spacer()

                // Bottom button
                if currentStep < 2 {
                    Button {
                        withAnimation {
                            currentStep += 1
                        }
                    } label: {
                        Text(currentStep == 0 ? "Get Started" : "Continue")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(AppColors.gradientPrimary)
                            )
                    }
                    .disabled(currentStep == 1 && !cloudKitManager.isSignedIn)
                    .opacity(currentStep == 1 && !cloudKitManager.isSignedIn ? 0.5 : 1)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            viewModel.setModelContext(modelContext)
        }
        .sheet(isPresented: $showShareSheet) {
            if let share = shareToPresent {
                CloudSharingView(share: share, container: CKContainer(identifier: "iCloud.com.yourteam.DuoWall"))
            }
        }
    }
}

// MARK: - Welcome Step

struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 24) {
            // App icon placeholder
            ZStack {
                Circle()
                    .fill(AppColors.gradientPrimary)
                    .frame(width: 120, height: 120)

                Image(systemName: "heart.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(.white)
            }
            .shadow(color: AppColors.primary.opacity(0.3), radius: 20, y: 10)

            VStack(spacing: 12) {
                Text("Welcome to DuoWall")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.textPrimary)

                Text("Your couple's life hub")
                    .font(.title3)
                    .foregroundStyle(AppColors.textSecondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                FeatureRow(icon: "fork.knife", title: "Plan Meals Together", color: .orange)
                FeatureRow(icon: "checklist", title: "Share Tasks & Chores", color: .blue)
                FeatureRow(icon: "dollarsign.circle.fill", title: "Track Savings Goals", color: .green)
                FeatureRow(icon: "map.fill", title: "Stay Connected", color: .purple)
            }
            .padding(.top, 20)
        }
        .padding(24)
    }
}

struct FeatureRow: View {
    let icon: String
    let title: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(title)
                .font(.body)
                .foregroundStyle(AppColors.textPrimary)

            Spacer()
        }
    }
}

// MARK: - iCloud Step

struct iCloudStep: View {
    @EnvironmentObject private var cloudKitManager: CloudKitManager

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(
                        cloudKitManager.isSignedIn
                            ? LinearGradient(colors: [.green, .mint], startPoint: .topLeading, endPoint: .bottomTrailing)
                            : LinearGradient(colors: [.gray.opacity(0.3), .gray.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .frame(width: 100, height: 100)

                Image(systemName: cloudKitManager.isSignedIn ? "checkmark.icloud.fill" : "icloud.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.white)
            }
            .shadow(color: cloudKitManager.isSignedIn ? .green.opacity(0.3) : .clear, radius: 20, y: 10)

            VStack(spacing: 12) {
                Text("iCloud Sync")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.textPrimary)

                Text(cloudKitManager.isSignedIn
                     ? "You're signed in! Your data will sync securely between you and your partner."
                     : "Please sign in to iCloud in Settings to sync data with your partner.")
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }

            if !cloudKitManager.isSignedIn {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack {
                        Image(systemName: "gear")
                        Text("Open Settings")
                    }
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(AppColors.primary, lineWidth: 2)
                    )
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                InfoRow(icon: "lock.shield.fill", text: "End-to-end encrypted")
                InfoRow(icon: "person.2.fill", text: "Shared only with your partner")
                InfoRow(icon: "iphone.and.arrow.forward", text: "Works offline, syncs when connected")
            }
            .padding(.top, 20)
        }
        .padding(24)
        .task {
            await cloudKitManager.checkAccountStatus()
        }
    }
}

struct InfoRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(AppColors.success)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
        }
    }
}

// MARK: - Create Space Step

struct CreateSpaceStep: View {
    @ObservedObject var viewModel: CoupleSpaceViewModel
    @EnvironmentObject private var cloudKitManager: CloudKitManager
    @EnvironmentObject private var appState: AppState
    @Binding var showShareSheet: Bool
    @Binding var shareToPresent: CKShare?

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(AppColors.gradientAccent)
                    .frame(width: 100, height: 100)

                Image(systemName: "person.2.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.white)
            }
            .shadow(color: AppColors.accent.opacity(0.3), radius: 20, y: 10)

            VStack(spacing: 12) {
                Text("Create Your Space")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.textPrimary)

                Text("Set up a private space for you and your partner to share.")
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }

            if viewModel.coupleSpace != nil {
                // Space created, show invite option
                VStack(spacing: 16) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Couple Space Created!")
                            .font(.headline)
                    }

                    Button {
                        Task {
                            if let share = await viewModel.createShareLink() {
                                shareToPresent = share
                                showShareSheet = true
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Invite Partner")
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(AppColors.gradientPrimary)
                        )
                    }

                    Button {
                        appState.coupleSpaceID = viewModel.coupleSpace?.id
                        appState.currentUserRecordName = cloudKitManager.userRecordName
                        appState.hasCompletedOnboarding = true
                    } label: {
                        Text("Skip for Now")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            } else {
                // Show create button
                Button {
                    Task {
                        await viewModel.createCoupleSpace()
                    }
                } label: {
                    HStack {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "plus.circle.fill")
                            Text("Create Couple Space")
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(AppColors.gradientPrimary)
                    )
                }
                .disabled(viewModel.isLoading)
            }

            if let error = viewModel.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(24)
    }
}

// MARK: - Cloud Sharing View (UIKit wrapper)

struct CloudSharingView: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowReadWrite, .allowPrivate]
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UICloudSharingController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator: NSObject, UICloudSharingControllerDelegate {
        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            print("Failed to save share: \(error)")
        }

        func itemTitle(for csc: UICloudSharingController) -> String? {
            "DuoWall Couple Space"
        }
    }
}

#Preview {
    OnboardingView()
        .environmentObject(CloudKitManager.shared)
        .environmentObject(AppState())
}
