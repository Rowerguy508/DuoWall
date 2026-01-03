import Foundation
import SwiftData
import CoreLocation
import MapKit
import CloudKit

@MainActor
final class MapViewModel: ObservableObject {
    @Published var myLocation: LocationStatus?
    @Published var partnerLocation: LocationStatus?
    @Published var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
        span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
    )
    @Published var isLoading = false
    @Published var error: String?

    private var modelContext: ModelContext?
    private let cloudKitManager = CloudKitManager.shared
    private let locationManager = LocationManager.shared

    var isSharingEnabled: Bool {
        myLocation?.isSharingEnabled ?? false
    }

    var partnerIsSharingEnabled: Bool {
        guard let partner = partnerLocation else { return false }
        guard partner.isSharingEnabled else { return false }

        // Check if expired
        if let expiresAt = partner.expiresAt, expiresAt < Date() {
            return false
        }

        return true
    }

    var myCoordinate: CLLocationCoordinate2D? {
        guard let location = myLocation,
              let lat = location.lastLatitude,
              let lng = location.lastLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    var partnerCoordinate: CLLocationCoordinate2D? {
        guard partnerIsSharingEnabled,
              let partner = partnerLocation,
              let lat = partner.lastLatitude,
              let lng = partner.lastLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    func loadData(coupleSpaceID: String, userRecordName: String, partnerRecordName: String?) {
        guard let context = modelContext else { return }

        // Load my location status
        let myPredicate = #Predicate<LocationStatus> { status in
            status.userRecordName == userRecordName
        }
        let myDescriptor = FetchDescriptor<LocationStatus>(predicate: myPredicate)
        myLocation = try? context.fetch(myDescriptor).first

        if myLocation == nil {
            // Create default location status
            let status = LocationStatus(
                userRecordName: userRecordName,
                isSharingEnabled: false,
                coupleSpaceID: coupleSpaceID
            )
            context.insert(status)
            try? context.save()
            myLocation = status
        }

        // Load partner location status
        if let partnerName = partnerRecordName {
            let partnerPredicate = #Predicate<LocationStatus> { status in
                status.userRecordName == partnerName
            }
            let partnerDescriptor = FetchDescriptor<LocationStatus>(predicate: partnerPredicate)
            partnerLocation = try? context.fetch(partnerDescriptor).first
        }

        // Update region based on available locations
        updateRegion()
    }

    func toggleSharing(enabled: Bool) async {
        guard var location = myLocation, let context = modelContext else { return }

        location.isSharingEnabled = enabled

        if enabled {
            // Set expiry based on current setting
            if let duration = location.expiry.duration {
                location.expiresAt = Date().addingTimeInterval(duration)
            } else {
                location.expiresAt = nil
            }

            // Start location updates
            locationManager.startUpdating(accuracy: location.accuracyMode)

            // Get current location
            if let currentLocation = await locationManager.getCurrentLocation() {
                location.lastLatitude = currentLocation.coordinate.latitude
                location.lastLongitude = currentLocation.coordinate.longitude
                location.lastUpdatedAt = Date()
            }
        } else {
            locationManager.stopUpdating()
        }

        try? context.save()
        self.myLocation = location

        // Sync to CloudKit
        Task {
            _ = try? await cloudKitManager.save(record: location.toCKRecord())
        }

        updateRegion()
    }

    func updateAccuracyMode(_ mode: LocationAccuracyMode) {
        guard var location = myLocation, let context = modelContext else { return }

        location.accuracyMode = mode

        if location.isSharingEnabled {
            locationManager.startUpdating(accuracy: mode)
        }

        try? context.save()
        self.myLocation = location

        Task {
            _ = try? await cloudKitManager.save(record: location.toCKRecord())
        }
    }

    func updateExpiry(_ expiry: LocationExpiry) {
        guard var location = myLocation, let context = modelContext else { return }

        location.expiry = expiry

        if location.isSharingEnabled {
            if let duration = expiry.duration {
                location.expiresAt = Date().addingTimeInterval(duration)
            } else {
                location.expiresAt = nil
            }
        }

        try? context.save()
        self.myLocation = location

        Task {
            _ = try? await cloudKitManager.save(record: location.toCKRecord())
        }
    }

    func updateMyLocation() async {
        guard var location = myLocation, location.isSharingEnabled, let context = modelContext else { return }

        if let currentLocation = await locationManager.getCurrentLocation() {
            location.lastLatitude = currentLocation.coordinate.latitude
            location.lastLongitude = currentLocation.coordinate.longitude
            location.lastUpdatedAt = Date()

            try? context.save()
            self.myLocation = location

            Task {
                _ = try? await cloudKitManager.save(record: location.toCKRecord())
            }

            updateRegion()
        }
    }

    func refreshPartnerLocation() async {
        guard let partnerName = partnerLocation?.userRecordName else { return }

        do {
            let predicate = NSPredicate(format: "userRecordName == %@", partnerName)
            let records = try await cloudKitManager.fetch(recordType: "LocationStatus", predicate: predicate, from: .shared)

            if let record = records.first {
                let status = record.toLocationStatus(coupleSpaceID: partnerLocation?.coupleSpaceID ?? "")

                if let context = modelContext {
                    if let existing = partnerLocation {
                        existing.isSharingEnabled = status.isSharingEnabled
                        existing.lastLatitude = status.lastLatitude
                        existing.lastLongitude = status.lastLongitude
                        existing.lastUpdatedAt = status.lastUpdatedAt
                        existing.expiresAt = status.expiresAt
                    } else {
                        context.insert(status)
                    }
                    try? context.save()
                    partnerLocation = status
                }

                updateRegion()
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func updateRegion() {
        var coordinates: [CLLocationCoordinate2D] = []

        if let myCoord = myCoordinate {
            coordinates.append(myCoord)
        }

        if let partnerCoord = partnerCoordinate {
            coordinates.append(partnerCoord)
        }

        guard !coordinates.isEmpty else { return }

        if coordinates.count == 1 {
            region = MKCoordinateRegion(
                center: coordinates[0],
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        } else {
            // Fit both coordinates
            let minLat = coordinates.map { $0.latitude }.min()!
            let maxLat = coordinates.map { $0.latitude }.max()!
            let minLng = coordinates.map { $0.longitude }.min()!
            let maxLng = coordinates.map { $0.longitude }.max()!

            let center = CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2,
                longitude: (minLng + maxLng) / 2
            )

            let span = MKCoordinateSpan(
                latitudeDelta: max(0.01, (maxLat - minLat) * 1.5),
                longitudeDelta: max(0.01, (maxLng - minLng) * 1.5)
            )

            region = MKCoordinateRegion(center: center, span: span)
        }
    }

    func centerOnMe() {
        if let coord = myCoordinate {
            region = MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        }
    }

    func centerOnPartner() {
        if let coord = partnerCoordinate {
            region = MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        }
    }
}
