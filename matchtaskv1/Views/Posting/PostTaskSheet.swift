import SwiftUI

// MARK: - PostTaskSheet
// Full-screen posting flow. Title-first approach with collapsible advanced options.

struct PostTaskSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = PostTaskViewModel()
    @State private var showAdvanced = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MTSpacing.xxl) {
                    // Title input — prominent
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("What do you need?")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(MTColor.textPrimary)

                        TextField("e.g. Pick up my laundry from Hill", text: $viewModel.title)
                            .font(.body)
                            .padding(MTSpacing.md)
                            .background(MTColor.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }

                    // Payout input
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Task Payout")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(MTColor.textPrimary)

                        HStack {
                            Text("$")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(MTColor.textSecondary)
                            TextField("0.00", text: $viewModel.payoutText)
                                .font(.title2)
                                .fontWeight(.bold)
                                .keyboardType(.decimalPad)
                        }
                        .padding(MTSpacing.md)
                        .background(MTColor.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                    }

                    // Deadline
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Complete By")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(MTColor.textPrimary)

                        DatePicker("Deadline", selection: $viewModel.completeByDate, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                    }

                    // Location type
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Location")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(MTColor.textPrimary)

                        Picker("Location", selection: $viewModel.locationType) {
                            Text("In Person").tag(TaskLocationType.physical)
                            Text("Remote").tag(TaskLocationType.remote)
                        }
                        .pickerStyle(.segmented)
                    }

                    // Location picker for physical tasks
                    if viewModel.locationType == .physical {
                        Button {
                            viewModel.showLocationPicker = true
                        } label: {
                            HStack {
                                Image(systemName: "mappin.circle")
                                Text(viewModel.latitude != nil ? "Location Set" : "Set Location")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .foregroundColor(viewModel.latitude != nil ? MTColor.success : MTColor.primary)
                            .padding(MTSpacing.md)
                            .background(MTColor.secondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                        }
                    }

                    // Category
                    VStack(alignment: .leading, spacing: MTSpacing.sm) {
                        Text("Category")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(MTColor.textPrimary)

                        Picker("Category", selection: $viewModel.category) {
                            ForEach(TaskCategory.allCases, id: \.self) { cat in
                                Text(cat.displayLabel).tag(cat)
                            }
                        }
                    }

                    // Advanced options (collapsible)
                    DisclosureGroup("More Options", isExpanded: $showAdvanced) {
                        VStack(spacing: MTSpacing.lg) {
                            // Description
                            VStack(alignment: .leading, spacing: MTSpacing.xs) {
                                Text("Description")
                                    .font(.caption)
                                    .foregroundColor(MTColor.textSecondary)
                                TextEditor(text: $viewModel.description)
                                    .frame(minHeight: 80)
                                    .padding(MTSpacing.xs)
                                    .background(MTColor.secondaryBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: MTRadius.sm))
                            }

                            // Proof requirement
                            VStack(alignment: .leading, spacing: MTSpacing.xs) {
                                Text("Proof Required")
                                    .font(.caption)
                                    .foregroundColor(MTColor.textSecondary)
                                Picker("Proof", selection: $viewModel.proofRequirement) {
                                    ForEach(ProofRequirement.allCases, id: \.self) { req in
                                        Text(req.displayLabel).tag(req)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }

                            // Multi-slot toggle
                            Toggle("Multiple Slots", isOn: $viewModel.isMultiSlot)

                            if viewModel.isMultiSlot {
                                Stepper("Slots: \(viewModel.totalSlots)", value: $viewModel.totalSlots, in: 2...100)
                            }

                            // Offers toggle
                            Toggle("Allow Custom Offers", isOn: $viewModel.offersEnabled)
                        }
                        .padding(.top, MTSpacing.sm)
                    }
                    .tint(MTColor.textSecondary)

                    // Fee breakdown
                    if viewModel.providerPayout > 0 {
                        FeeBreakdownCard(breakdown: viewModel.feeBreakdown)
                    }

                    // Error
                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(MTColor.error)
                    }

                    // Post button
                    Button {
                        Task { await postTask() }
                    } label: {
                        Group {
                            if viewModel.isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Post Task")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(viewModel.isValid ? MTColor.primary : MTColor.border)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: MTRadius.md))
                    }
                    .disabled(!viewModel.isValid || viewModel.isLoading)
                }
                .padding(MTSpacing.xl)
            }
            .background(MTColor.background)
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $viewModel.showLocationPicker) {
                LocationPickerView(
                    latitude: $viewModel.latitude,
                    longitude: $viewModel.longitude,
                    radius: $viewModel.radiusMeters
                )
            }
            .onChange(of: viewModel.isPostSuccessful) { _, success in
                if success { dismiss() }
            }
        }
    }

    private func postTask() async {
        guard let userId = appState.authUserId, let token = appState.accessToken else { return }
        await viewModel.postTask(creatorId: userId, accessToken: token)
    }
}

#Preview {
    PostTaskSheet()
        .environment(AppState())
}
