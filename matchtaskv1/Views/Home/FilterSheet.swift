import SwiftUI

// MARK: - FilterSheet
// Filter and sort controls for the feed.

struct FilterSheet: View {
    @Bindable var viewModel: FeedViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var payoutText = ""

    var body: some View {
        NavigationStack {
            Form {
                // Sort
                Section("Sort By") {
                    Picker("Sort", selection: $viewModel.sortBy) {
                        ForEach(FeedSortOption.allCases, id: \.self) { option in
                            Text(option.displayLabel).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Category filter
                Section("Category") {
                    Picker("Category", selection: $viewModel.selectedCategory) {
                        Text("All Categories").tag(TaskCategory?.none)
                        ForEach(TaskCategory.allCases, id: \.self) { category in
                            Text(category.displayLabel).tag(TaskCategory?.some(category))
                        }
                    }
                }

                // Location type
                Section("Location") {
                    Picker("Type", selection: $viewModel.selectedLocationType) {
                        Text("All").tag(TaskLocationType?.none)
                        Text("In Person").tag(TaskLocationType?.some(.physical))
                        Text("Remote").tag(TaskLocationType?.some(.remote))
                    }
                    .pickerStyle(.segmented)
                }

                // Minimum payout
                Section("Minimum Payout") {
                    TextField("$0.00", text: $payoutText)
                        .keyboardType(.decimalPad)
                        .onChange(of: payoutText) { _, newValue in
                            viewModel.minPayout = Double(newValue)
                        }
                }

                // Clear filters
                Section {
                    Button("Clear All Filters") {
                        viewModel.clearFilters()
                        payoutText = ""
                    }
                    .foregroundColor(MTColor.error)
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                if let payout = viewModel.minPayout {
                    payoutText = String(format: "%.2f", payout)
                }
            }
        }
    }
}
