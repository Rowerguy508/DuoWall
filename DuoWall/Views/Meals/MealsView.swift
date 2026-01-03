import SwiftUI
import SwiftData

struct MealsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext

    @StateObject private var viewModel = MealsViewModel()

    @State private var showAddMeal = false
    @State private var selectedMeal: MealEntry?
    @State private var showGroceryList = false
    @State private var showRecipes = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Week Navigation
                    weekNavigationSection

                    // Week View
                    weekGridSection

                    // Quick Actions
                    quickActionsSection

                    // Grocery List Preview
                    groceryPreviewSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
            .background(AppColors.background)
            .navigationTitle("Meal Plan")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddMeal = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(AppColors.primary)
                    }
                }
            }
            .sheet(isPresented: $showAddMeal) {
                AddMealView(viewModel: viewModel)
            }
            .sheet(item: $selectedMeal) { meal in
                MealDetailView(meal: meal, viewModel: viewModel)
            }
            .sheet(isPresented: $showGroceryList) {
                GroceryListView(viewModel: viewModel)
            }
            .sheet(isPresented: $showRecipes) {
                RecipesListView(viewModel: viewModel)
            }
        }
        .onAppear {
            loadData()
        }
    }

    // MARK: - Week Navigation

    private var weekNavigationSection: some View {
        HStack {
            Button {
                viewModel.goToPreviousWeek()
                loadData()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .foregroundStyle(AppColors.primary)
            }

            Spacer()

            VStack(spacing: 2) {
                Text(weekRangeText)
                    .font(.headline)
                    .foregroundStyle(AppColors.textPrimary)

                if viewModel.selectedWeekStart.isSameWeek(as: Date()) {
                    Text("This Week")
                        .font(.caption)
                        .foregroundStyle(AppColors.primary)
                }
            }

            Spacer()

            Button {
                viewModel.goToNextWeek()
                loadData()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.title3)
                    .foregroundStyle(AppColors.primary)
            }
        }
        .padding(.horizontal, 8)
    }

    private var weekRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let start = formatter.string(from: viewModel.selectedWeekStart)
        let end = formatter.string(from: viewModel.selectedWeekStart.endOfWeek)
        return "\(start) - \(end)"
    }

    // MARK: - Week Grid

    private var weekGridSection: some View {
        VStack(spacing: 0) {
            // Day headers
            HStack(spacing: 0) {
                ForEach(viewModel.weekDays, id: \.self) { day in
                    VStack(spacing: 4) {
                        Text(day.shortWeekdayName)
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)

                        Text("\(Calendar.current.component(.day, from: day))")
                            .font(.subheadline)
                            .fontWeight(day.isSameDay(as: Date()) ? .bold : .regular)
                            .foregroundStyle(day.isSameDay(as: Date()) ? AppColors.primary : AppColors.textPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(day.isSameDay(as: Date()) ? AppColors.primary.opacity(0.1) : Color.clear)
                }
            }
            .background(AppColors.cardBackground)

            // Meal types
            ForEach(MealType.allCases, id: \.self) { mealType in
                mealTypeRow(mealType)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    private func mealTypeRow(_ mealType: MealType) -> some View {
        VStack(spacing: 0) {
            Divider()

            HStack(spacing: 0) {
                ForEach(viewModel.weekDays, id: \.self) { day in
                    let meal = viewModel.currentWeekMeals[day.startOfDay]?[mealType]

                    Button {
                        if let meal = meal {
                            selectedMeal = meal
                        } else {
                            // Create new meal for this slot
                            showAddMeal = true
                        }
                    } label: {
                        VStack(spacing: 4) {
                            if let meal = meal {
                                Image(systemName: mealType.icon)
                                    .font(.caption)
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(mealTypeColor(mealType))
                                    .clipShape(Circle())

                                Text(meal.title)
                                    .font(.caption2)
                                    .foregroundStyle(AppColors.textPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                            } else {
                                Image(systemName: "plus")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.textSecondary.opacity(0.5))
                                    .frame(width: 24, height: 24)
                                    .background(AppColors.background)
                                    .clipShape(Circle())
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 70)
                        .background(day.isSameDay(as: Date()) ? AppColors.primary.opacity(0.05) : AppColors.cardBackground)
                    }

                    if day != viewModel.weekDays.last {
                        Divider()
                    }
                }
            }
        }
    }

    private func mealTypeColor(_ type: MealType) -> Color {
        switch type {
        case .breakfast: return .orange
        case .lunch: return .green
        case .dinner: return .purple
        }
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        HStack(spacing: 12) {
            QuickActionButton(
                icon: "book.fill",
                label: "Recipes",
                color: .purple
            ) {
                showRecipes = true
            }

            QuickActionButton(
                icon: "cart.fill",
                label: "Grocery List",
                color: .green
            ) {
                showGroceryList = true
            }

            QuickActionButton(
                icon: "arrow.clockwise",
                label: "Generate List",
                color: .blue
            ) {
                viewModel.generateGroceryList()
                appState.showToast("Grocery list updated!")
            }
        }
    }

    // MARK: - Grocery Preview

    private var groceryPreviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "cart.fill")
                    .foregroundStyle(.green)
                Text("Grocery List")
                    .font(.headline)
                    .foregroundStyle(AppColors.textPrimary)

                Spacer()

                Text("\(viewModel.uncheckedGroceryItems.count) items")
                    .font(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            if viewModel.uncheckedGroceryItems.isEmpty {
                Text("No items yet. Generate from your meal plan!")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(viewModel.uncheckedGroceryItems.prefix(5)), id: \.id) { item in
                        HStack {
                            Image(systemName: "circle")
                                .font(.caption)
                                .foregroundStyle(AppColors.textSecondary)

                            Text(item.name)
                                .font(.subheadline)
                                .foregroundStyle(AppColors.textPrimary)

                            Spacer()

                            Text(item.quantity)
                                .font(.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                    }

                    if viewModel.uncheckedGroceryItems.count > 5 {
                        Button {
                            showGroceryList = true
                        } label: {
                            Text("View all \(viewModel.uncheckedGroceryItems.count) items")
                                .font(.caption)
                                .foregroundStyle(AppColors.primary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(AppColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
    }

    // MARK: - Data Loading

    private func loadData() {
        viewModel.setModelContext(modelContext)

        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        viewModel.loadData(coupleSpaceID: spaceID, userRecordName: userRecordName)
    }
}

// MARK: - Quick Action Button

struct QuickActionButton: View {
    let icon: String
    let label: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)

                Text(label)
                    .font(.caption)
                    .foregroundStyle(AppColors.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
        }
    }
}

#Preview {
    MealsView()
        .environmentObject(AppState())
}
