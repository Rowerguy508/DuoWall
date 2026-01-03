import SwiftUI

struct GroceryListView: View {
    @ObservedObject var viewModel: MealsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showAddItem = false
    @State private var selectedStore: GroceryStore?

    var filteredItems: [GroceryItem] {
        if let store = selectedStore {
            return viewModel.groceryItems.filter { $0.store == store }
        }
        return viewModel.groceryItems
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Store filter
                storeFilterSection

                // List
                if filteredItems.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(GroceryCategory.allCases, id: \.self) { category in
                            let categoryItems = filteredItems.filter { $0.category == category }
                            if !categoryItems.isEmpty {
                                Section {
                                    ForEach(categoryItems, id: \.id) { item in
                                        GroceryItemRow(item: item, viewModel: viewModel)
                                    }
                                    .onDelete { indexSet in
                                        deleteItems(categoryItems, at: indexSet)
                                    }
                                } header: {
                                    Label(category.displayName, systemImage: category.icon)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .background(AppColors.background)
            .navigationTitle("Grocery List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showAddItem = true
                        } label: {
                            Label("Add Item", systemImage: "plus")
                        }

                        Button {
                            viewModel.clearCheckedItems()
                        } label: {
                            Label("Clear Checked", systemImage: "trash")
                        }

                        Button {
                            viewModel.generateGroceryList()
                        } label: {
                            Label("Regenerate from Meals", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showAddItem) {
                AddGroceryItemView(viewModel: viewModel)
            }
        }
    }

    private var storeFilterSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "All",
                    isSelected: selectedStore == nil
                ) {
                    selectedStore = nil
                }

                ForEach(GroceryStore.allCases.filter { $0 != .any }, id: \.self) { store in
                    FilterChip(
                        title: store.displayName,
                        isSelected: selectedStore == store
                    ) {
                        selectedStore = store
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(AppColors.cardBackground)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 60))
                .foregroundStyle(AppColors.textSecondary.opacity(0.5))

            Text("Your grocery list is empty")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            Text("Add items manually or generate from your meal plan")
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)

            Button {
                showAddItem = true
            } label: {
                Label("Add Item", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(AppColors.primary)
                    .clipShape(Capsule())
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func deleteItems(_ items: [GroceryItem], at indexSet: IndexSet) {
        for index in indexSet {
            viewModel.deleteGroceryItem(items[index])
        }
    }
}

struct GroceryItemRow: View {
    let item: GroceryItem
    @ObservedObject var viewModel: MealsViewModel

    var body: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.toggleGroceryItem(item)
            } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isChecked ? .green : AppColors.textSecondary)
                    .font(.title3)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.body)
                    .foregroundStyle(item.isChecked ? AppColors.textSecondary : AppColors.textPrimary)
                    .strikethrough(item.isChecked)

                if item.store != .any {
                    Text(item.store.displayName)
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }

            Spacer()

            Text(item.quantity)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.toggleGroceryItem(item)
        }
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? .white : AppColors.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected ? AppColors.primary : AppColors.background)
                )
        }
    }
}

// MARK: - Add Grocery Item View

struct AddGroceryItemView: View {
    @ObservedObject var viewModel: MealsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var quantity = "1"
    @State private var category: GroceryCategory = .other
    @State private var store: GroceryStore = .any

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item Name", text: $name)

                    TextField("Quantity", text: $quantity)
                }

                Section {
                    Picker("Category", selection: $category) {
                        ForEach(GroceryCategory.allCases, id: \.self) { cat in
                            Label(cat.displayName, systemImage: cat.icon)
                                .tag(cat)
                        }
                    }

                    Picker("Store", selection: $store) {
                        ForEach(GroceryStore.allCases, id: \.self) { store in
                            Text(store.displayName).tag(store)
                        }
                    }
                }
            }
            .navigationTitle("Add Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addItem()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }

    private func addItem() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        let item = GroceryItem(
            name: name,
            quantity: quantity,
            category: category,
            store: store,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addGroceryItem(item)
        dismiss()
    }
}

// MARK: - Recipes List View

struct RecipesListView: View {
    @ObservedObject var viewModel: MealsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showAddRecipe = false
    @State private var searchText = ""

    var filteredRecipes: [Recipe] {
        if searchText.isEmpty {
            return viewModel.recipes
        }
        return viewModel.recipes.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.tags.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if filteredRecipes.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(filteredRecipes, id: \.id) { recipe in
                            RecipeRow(recipe: recipe)
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                viewModel.deleteRecipe(filteredRecipes[index])
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .searchable(text: $searchText, prompt: "Search recipes")
            .navigationTitle("Recipes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddRecipe = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddRecipe) {
                AddRecipeView(viewModel: viewModel)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "book.closed")
                .font(.system(size: 60))
                .foregroundStyle(AppColors.textSecondary.opacity(0.5))

            Text("No recipes yet")
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            Text("Save your favorite meals as recipes")
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)

            Button {
                showAddRecipe = true
            } label: {
                Label("Add Recipe", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(AppColors.primary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(recipe.title)
                .font(.headline)
                .foregroundStyle(AppColors.textPrimary)

            HStack(spacing: 12) {
                if let prep = recipe.prepTimeMinutes {
                    Label("\(prep) min prep", systemImage: "clock")
                }
                if let cook = recipe.cookTimeMinutes {
                    Label("\(cook) min cook", systemImage: "flame")
                }
                Label("\(recipe.servings) servings", systemImage: "person.2")
            }
            .font(.caption)
            .foregroundStyle(AppColors.textSecondary)

            if !recipe.tags.isEmpty {
                HStack {
                    ForEach(recipe.tags.prefix(3), id: \.self) { tag in
                        Text(tag)
                            .font(.caption2)
                            .foregroundStyle(AppColors.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(AppColors.primary.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Add Recipe View

struct AddRecipeView: View {
    @ObservedObject var viewModel: MealsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var servings = 2
    @State private var prepTime = ""
    @State private var cookTime = ""
    @State private var ingredientsText = ""
    @State private var stepsText = ""
    @State private var tagsText = ""
    @State private var notes = ""
    @State private var visibility: Visibility = .publicVisible

    var body: some View {
        NavigationStack {
            Form {
                Section("Basic Info") {
                    TextField("Recipe Name", text: $title)
                    Stepper("Servings: \(servings)", value: $servings, in: 1...20)

                    HStack {
                        TextField("Prep Time (min)", text: $prepTime)
                            .keyboardType(.numberPad)
                        TextField("Cook Time (min)", text: $cookTime)
                            .keyboardType(.numberPad)
                    }
                }

                Section("Ingredients (one per line)") {
                    TextEditor(text: $ingredientsText)
                        .frame(minHeight: 100)
                }

                Section("Steps (one per line)") {
                    TextEditor(text: $stepsText)
                        .frame(minHeight: 100)
                }

                Section("Tags (comma separated)") {
                    TextField("e.g., quick, healthy, vegetarian", text: $tagsText)
                }

                Section {
                    Picker("Visibility", selection: $visibility) {
                        ForEach(Visibility.allCases, id: \.self) { vis in
                            Label(vis.displayName, systemImage: vis.icon)
                                .tag(vis)
                        }
                    }

                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Add Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveRecipe()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }

    private func saveRecipe() {
        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        let ingredients = ingredientsText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let steps = stepsText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let tags = tagsText
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let recipe = Recipe(
            title: title,
            notes: notes,
            servings: servings,
            tags: tags,
            ingredients: ingredients,
            steps: steps,
            prepTimeMinutes: Int(prepTime),
            cookTimeMinutes: Int(cookTime),
            visibility: visibility,
            ownerUserRecordName: userRecordName,
            coupleSpaceID: spaceID
        )

        viewModel.addRecipe(recipe)
        dismiss()
    }
}

#Preview {
    GroceryListView(viewModel: MealsViewModel())
        .environmentObject(AppState())
}
