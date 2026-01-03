import SwiftUI

struct RootView: View {
    @EnvironmentObject private var cloudKitManager: CloudKitManager
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if !appState.hasCompletedOnboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .overlay(alignment: .top) {
            if appState.showToast, let message = appState.toastMessage {
                ToastView(message: message)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .alert("Partner Connected!", isPresented: $appState.showShareAcceptedAlert) {
            Button("OK") { }
        } message: {
            Text("You've successfully joined your partner's Couple Space. Welcome to DuoWall!")
        }
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            MealsView()
                .tabItem {
                    Label("Meals", systemImage: "fork.knife")
                }
                .tag(1)

            TasksView()
                .tabItem {
                    Label("Tasks", systemImage: "checklist")
                }
                .tag(2)

            BudgetsView()
                .tabItem {
                    Label("Budget", systemImage: "dollarsign.circle.fill")
                }
                .tag(3)

            MapTabView()
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(4)
        }
        .tint(AppColors.primary)
    }
}

// MARK: - Toast View

struct ToastView: View {
    let message: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)

            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 25)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.1), radius: 10, y: 5)
        )
        .padding(.top, 60)
    }
}

// MARK: - App Colors

enum AppColors {
    static let primary = Color(red: 0.96, green: 0.45, blue: 0.68) // Soft pink
    static let secondary = Color(red: 0.55, green: 0.48, blue: 0.93) // Soft purple
    static let accent = Color(red: 0.98, green: 0.72, blue: 0.58) // Peach
    static let success = Color(red: 0.47, green: 0.82, blue: 0.63) // Mint green
    static let warning = Color(red: 1.0, green: 0.76, blue: 0.30) // Warm yellow
    static let background = Color(red: 0.98, green: 0.97, blue: 0.96) // Warm white
    static let cardBackground = Color.white
    static let textPrimary = Color(red: 0.15, green: 0.15, blue: 0.20)
    static let textSecondary = Color(red: 0.45, green: 0.45, blue: 0.50)

    static let gradientPrimary = LinearGradient(
        colors: [primary, secondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientAccent = LinearGradient(
        colors: [accent, primary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let gradientBackground = LinearGradient(
        colors: [Color(red: 0.98, green: 0.96, blue: 0.98), Color(red: 0.96, green: 0.98, blue: 1.0)],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Preview

#Preview {
    RootView()
        .environmentObject(CloudKitManager.shared)
        .environmentObject(LocationManager.shared)
        .environmentObject(AppState())
}
