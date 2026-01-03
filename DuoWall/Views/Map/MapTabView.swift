import SwiftUI
import SwiftData
import MapKit

struct MapTabView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.modelContext) private var modelContext

    @StateObject private var viewModel = MapViewModel()

    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                // Map
                Map(coordinateRegion: $viewModel.region, annotationItems: annotations) { item in
                    MapAnnotation(coordinate: item.coordinate) {
                        LocationPin(item: item)
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                // Overlay controls
                VStack {
                    Spacer()

                    // Bottom card
                    bottomCard
                }
            }
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task {
                            await viewModel.refreshPartnerLocation()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(AppColors.primary)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                LocationSettingsView(viewModel: viewModel)
            }
        }
        .onAppear {
            loadData()
        }
    }

    // MARK: - Annotations

    private var annotations: [LocationAnnotation] {
        var items: [LocationAnnotation] = []

        if let myCoord = viewModel.myCoordinate {
            items.append(LocationAnnotation(
                id: "me",
                coordinate: myCoord,
                isMe: true,
                name: "Me",
                lastUpdated: viewModel.myLocation?.lastUpdatedAt
            ))
        }

        if let partnerCoord = viewModel.partnerCoordinate {
            items.append(LocationAnnotation(
                id: "partner",
                coordinate: partnerCoord,
                isMe: false,
                name: "Partner",
                lastUpdated: viewModel.partnerLocation?.lastUpdatedAt
            ))
        }

        return items
    }

    // MARK: - Bottom Card

    private var bottomCard: some View {
        VStack(spacing: 16) {
            // Sharing status
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Location Sharing")
                        .font(.headline)
                        .foregroundStyle(AppColors.textPrimary)

                    Text(sharingStatusText)
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { viewModel.isSharingEnabled },
                    set: { enabled in
                        Task {
                            await viewModel.toggleSharing(enabled: enabled)
                        }
                    }
                ))
                .tint(AppColors.primary)
            }

            Divider()

            // Quick actions
            HStack(spacing: 16) {
                Button {
                    viewModel.centerOnMe()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.title3)
                        Text("Me")
                            .font(.caption)
                    }
                    .foregroundStyle(AppColors.primary)
                    .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.myCoordinate == nil)

                Button {
                    viewModel.centerOnPartner()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "heart.fill")
                            .font(.title3)
                        Text("Partner")
                            .font(.caption)
                    }
                    .foregroundStyle(viewModel.partnerCoordinate != nil ? AppColors.primary : AppColors.textSecondary.opacity(0.5))
                    .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.partnerCoordinate == nil)

                Button {
                    Task {
                        await viewModel.updateMyLocation()
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.title3)
                        Text("Update")
                            .font(.caption)
                    }
                    .foregroundStyle(viewModel.isSharingEnabled ? AppColors.primary : AppColors.textSecondary.opacity(0.5))
                    .frame(maxWidth: .infinity)
                }
                .disabled(!viewModel.isSharingEnabled)
            }

            // Partner status
            if viewModel.partnerIsSharingEnabled {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Partner is sharing location")
                            .font(.caption)
                            .foregroundStyle(AppColors.textPrimary)

                        if let lastUpdated = viewModel.partnerLocation?.lastUpdatedAt {
                            Text("Updated \(lastUpdated.formatted(.relative(presentation: .named)))")
                                .font(.caption2)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                    }

                    Spacer()
                }
                .padding(12)
                .background(Color.green.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else if viewModel.partnerLocation != nil {
                HStack {
                    Image(systemName: "location.slash.fill")
                        .foregroundStyle(.orange)

                    Text("Partner location sharing is off")
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)

                    Spacer()
                }
                .padding(12)
                .background(Color.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(
            AppColors.cardBackground
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .shadow(color: .black.opacity(0.1), radius: 20, y: -5)
        )
        .padding()
    }

    private var sharingStatusText: String {
        guard viewModel.isSharingEnabled else {
            return "Your location is not being shared"
        }

        if let expiry = viewModel.myLocation?.expiresAt {
            return "Sharing until \(expiry.formatted(date: .omitted, time: .shortened))"
        }

        return "Sharing continuously"
    }

    // MARK: - Data Loading

    private func loadData() {
        viewModel.setModelContext(modelContext)

        guard let spaceID = appState.coupleSpaceID,
              let userRecordName = appState.currentUserRecordName else { return }

        viewModel.loadData(
            coupleSpaceID: spaceID,
            userRecordName: userRecordName,
            partnerRecordName: nil // Would be loaded from CoupleSpace
        )
    }
}

// MARK: - Location Annotation

struct LocationAnnotation: Identifiable {
    let id: String
    let coordinate: CLLocationCoordinate2D
    let isMe: Bool
    let name: String
    let lastUpdated: Date?
}

struct LocationPin: View {
    let item: LocationAnnotation

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(item.isMe ? AppColors.primary : Color.purple)
                    .frame(width: 44, height: 44)
                    .shadow(color: .black.opacity(0.2), radius: 4, y: 2)

                Image(systemName: item.isMe ? "person.fill" : "heart.fill")
                    .foregroundStyle(.white)
                    .font(.title3)
            }

            Text(item.name)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundStyle(AppColors.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                )
        }
    }
}

// MARK: - Location Settings View

struct LocationSettingsView: View {
    @ObservedObject var viewModel: MapViewModel
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Share My Location", isOn: Binding(
                        get: { viewModel.isSharingEnabled },
                        set: { enabled in
                            Task {
                                await viewModel.toggleSharing(enabled: enabled)
                            }
                        }
                    ))
                } header: {
                    Text("Location Sharing")
                } footer: {
                    Text("When enabled, your partner can see your location on the map.")
                }

                if viewModel.isSharingEnabled {
                    Section("Accuracy") {
                        Picker("Accuracy Mode", selection: Binding(
                            get: { viewModel.myLocation?.accuracyMode ?? .approximate },
                            set: { viewModel.updateAccuracyMode($0) }
                        )) {
                            ForEach(LocationAccuracyMode.allCases, id: \.self) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                    }

                    Section("Auto-Expire") {
                        Picker("Stop Sharing After", selection: Binding(
                            get: { viewModel.myLocation?.expiry ?? .oneHour },
                            set: { viewModel.updateExpiry($0) }
                        )) {
                            ForEach(LocationExpiry.allCases, id: \.self) { expiry in
                                Text(expiry.displayName).tag(expiry)
                            }
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Permission Status")
                        Spacer()
                        Text(permissionText)
                            .foregroundStyle(AppColors.textSecondary)
                    }

                    if locationManager.authorizationStatus != .authorizedWhenInUse &&
                        locationManager.authorizationStatus != .authorizedAlways {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label("Open Settings", systemImage: "gear")
                        }
                    }
                } header: {
                    Text("Permissions")
                } footer: {
                    Text("Location permission is required to share your location with your partner.")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Battery-Friendly", systemImage: "battery.100")
                            .foregroundStyle(.green)

                        Text("DuoWall uses significant location changes and on-screen updates to minimize battery usage.")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Location Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var permissionText: String {
        switch locationManager.authorizationStatus {
        case .notDetermined: return "Not Set"
        case .restricted: return "Restricted"
        case .denied: return "Denied"
        case .authorizedWhenInUse: return "When In Use"
        case .authorizedAlways: return "Always"
        @unknown default: return "Unknown"
        }
    }
}

#Preview {
    MapTabView()
        .environmentObject(AppState())
        .environmentObject(LocationManager.shared)
}
