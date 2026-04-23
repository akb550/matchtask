import SwiftUI
import os
import MapKit

// MARK: - LocationPickerView
// Map-based location selector with adjustable radius for physical tasks.

struct LocationPickerView: View {
    @Binding var latitude: Double?
    @Binding var longitude: Double?
    @Binding var radius: Double
    @Environment(\.dismiss) private var dismiss

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var radiusDisplay: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Map
                Map(position: $cameraPosition) {
                    if let coord = selectedCoordinate {
                        // Pin marker
                        Annotation("Task Location", coordinate: coord) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.title)
                                .foregroundColor(MTColor.primary)
                        }

                        // Radius circle
                        MapCircle(center: coord, radius: radius)
                            .foregroundStyle(MTColor.primary.opacity(0.15))
                            .stroke(MTColor.primary, lineWidth: 1.5)
                    }
                }
                .onTapGesture { position in
                    // MapKit tap-to-coordinate requires MapReader in iOS 17+
                    // For now, use center of visible region as fallback
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Controls
                VStack(spacing: MTSpacing.lg) {
                    // Radius slider
                    VStack(alignment: .leading, spacing: MTSpacing.xs) {
                        Text("Radius: \(radiusInMiles)")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(MTColor.textPrimary)

                        Slider(value: $radius, in: 100...8000, step: 100)
                            .tint(MTColor.primary)
                    }

                    // Set to current location
                    Button {
                        useCurrentLocation()
                    } label: {
                        Label("Use Current Location", systemImage: "location.fill")
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(MTColor.secondaryBackground)
                            .foregroundColor(MTColor.primary)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }

                    // Confirm
                    Button {
                        if let coord = selectedCoordinate {
                            latitude = coord.latitude
                            longitude = coord.longitude
                        }
                        dismiss()
                    } label: {
                        Text("Confirm Location")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(selectedCoordinate != nil ? MTColor.primary : MTColor.border)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                    }
                    .disabled(selectedCoordinate == nil)
                }
                .padding(MTSpacing.xl)
                .background(MTColor.cardBackground)
            }
            .navigationTitle("Set Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                // Initialize with existing coordinates or default campus location
                if let lat = latitude, let lng = longitude {
                    let coord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                    selectedCoordinate = coord
                    cameraPosition = .region(MKCoordinateRegion(center: coord, latitudinalMeters: radius * 3, longitudinalMeters: radius * 3))
                } else {
                    useCurrentLocation()
                }
            }
        }
    }

    private var radiusInMiles: String {
        let miles = radius / 1609.34
        return String(format: "%.1f mi", miles)
    }

    private func useCurrentLocation() {
        // Default to a campus center coordinate as placeholder
        // Real implementation would use CLLocationManager
        let defaultCoord = CLLocationCoordinate2D(latitude: 34.0689, longitude: -118.4452) // UCLA
        selectedCoordinate = defaultCoord
        cameraPosition = .region(MKCoordinateRegion(center: defaultCoord, latitudinalMeters: radius * 3, longitudinalMeters: radius * 3))
        AppLogger.ui.debug("Location set to: \(defaultCoord.latitude), \(defaultCoord.longitude)")
    }
}
