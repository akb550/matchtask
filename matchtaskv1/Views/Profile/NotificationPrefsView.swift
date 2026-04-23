import SwiftUI

// MARK: - NotificationPrefsView
// User-configurable notification preferences.

struct NotificationPrefsView: View {
    @Binding var prefs: NotificationPreference?
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var minPayoutText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("General") {
                    Toggle("Push Notifications", isOn: binding(\.pushEnabled, default: true))
                    Toggle("Work Mode", isOn: binding(\.workModeEnabled, default: false))
                }

                Section("Filters") {
                    HStack {
                        Text("Min Payout")
                        Spacer()
                        TextField("$0", text: $minPayoutText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }

                    HStack {
                        Text("Max Distance")
                        Spacer()
                        Text(distanceLabel)
                            .foregroundColor(MTColor.textSecondary)
                    }

                    if let prefs {
                        Slider(value: Binding(
                            get: { prefs.maxDistanceMeters },
                            set: { self.prefs?.maxDistanceMeters = $0 }
                        ), in: 200...16000, step: 200)
                    }
                }

                Section("Categories") {
                    ForEach(TaskCategory.allCases, id: \.self) { category in
                        Toggle(category.displayLabel, isOn: categoryBinding(category))
                    }
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        prefs?.minPayoutThreshold = Double(minPayoutText) ?? 0
                        Task { await savePrefs() }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                if let threshold = prefs?.minPayoutThreshold {
                    minPayoutText = threshold > 0 ? String(format: "%.0f", threshold) : ""
                }
            }
        }
    }

    private var distanceLabel: String {
        guard let meters = prefs?.maxDistanceMeters else { return "--" }
        let miles = meters / 1609.34
        return String(format: "%.1f mi", miles)
    }

    private func binding(_ keyPath: WritableKeyPath<NotificationPreference, Bool>, default defaultValue: Bool) -> Binding<Bool> {
        Binding(
            get: { prefs?[keyPath: keyPath] ?? defaultValue },
            set: { prefs?[keyPath: keyPath] = $0 }
        )
    }

    private func categoryBinding(_ category: TaskCategory) -> Binding<Bool> {
        Binding(
            get: { prefs?.enabledCategories.contains(category) ?? true },
            set: { enabled in
                if enabled {
                    if !(prefs?.enabledCategories.contains(category) ?? false) {
                        prefs?.enabledCategories.append(category)
                    }
                } else {
                    prefs?.enabledCategories.removeAll { $0 == category }
                }
            }
        )
    }

    private func savePrefs() async {
        guard let token = appState.accessToken, let prefs else { return }
        try? await NotificationService.shared.updatePreferences(prefs, accessToken: token)
    }
}
