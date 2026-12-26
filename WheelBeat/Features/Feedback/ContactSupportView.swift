import SwiftUI

struct FeedbackSubject: Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String

    static let all: [FeedbackSubject] = [
        FeedbackSubject(id: "general", title: "General", icon: "bubble.left.fill"),
        FeedbackSubject(id: "feature", title: "Feature Suggestion", icon: "lightbulb.fill"),
        FeedbackSubject(id: "bug", title: "Bug Report", icon: "ant.fill"),
        FeedbackSubject(id: "usage", title: "Usage Question", icon: "questionmark.circle.fill"),
        FeedbackSubject(id: "performance", title: "Performance Issue", icon: "gauge.with.dots.needle.67percent"),
        FeedbackSubject(id: "ui", title: "UI Improvement", icon: "paintpalette.fill"),
        FeedbackSubject(id: "other", title: "Other", icon: "ellipsis.circle.fill")
    ]
}

@MainActor
final class ContactSupportViewModel: ObservableObject {
    @Published var selectedSubjectID = "general"
    @Published var customSubject = ""
    @Published var name = ""
    @Published var email = ""
    @Published var message = ""
    @Published var isSending = false
    @Published var successMessage: String?
    @Published var errorMessage: String?

    let messageLimit = 1000

    var selectedSubject: FeedbackSubject {
        FeedbackSubject.all.first { $0.id == selectedSubjectID } ?? FeedbackSubject.all[0]
    }

    var trimmedSubject: String {
        if selectedSubjectID == "other" {
            return customSubject.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return selectedSubject.title
    }

    var isEmailValid: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^[A-Z0-9a-z._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#
        return trimmed.range(of: pattern, options: .regularExpression) != nil
    }

    var canSubmit: Bool {
        !isSending && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && isEmailValid && !trimmedSubject.isEmpty && !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func select(_ subject: FeedbackSubject) {
        selectedSubjectID = subject.id
        errorMessage = nil
        WBHaptics.selection()
    }

    func submit() async {
        guard canSubmit else { return }
        isSending = true
        successMessage = nil
        errorMessage = nil
        defer { isSending = false }
        do {
            _ = try await FeedbackClient.shared.send(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                subject: trimmedSubject,
                message: message.trimmingCharacters(in: .whitespacesAndNewlines),
                appName: "WheelBeat"
            )
            successMessage = String(localized: "Thank you! Your feedback has been sent.")
            WBHaptics.success()
            name = ""
            email = ""
            message = ""
            customSubject = ""
            selectedSubjectID = "general"
        } catch {
            errorMessage = error.localizedDescription
            WBHaptics.warning()
        }
    }
}

struct ContactSupportView: View {
    private enum Field: Hashable {
        case name, email, message
    }

    @StateObject private var viewModel = ContactSupportViewModel()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                subjectSection
                if viewModel.selectedSubjectID == "other" {
                    customSubjectField
                }
                nameField
                emailField
                messageField
                submitButton
                privacyMicrocopy
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Contact Support")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
            }
        }
        .alert("Thank you!", isPresented: Binding(get: { viewModel.successMessage != nil }, set: { if !$0 { viewModel.successMessage = nil } })) {
            Button("Done", role: .cancel) {}
        } message: {
            Text(viewModel.successMessage ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("How can we help?")
                .font(.system(.title2, design: .rounded, weight: .bold))
            Text("Pick a topic, tell us what's on your mind, and we'll reply by email.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var subjectSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Subject")
                .font(.headline)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(FeedbackSubject.all.filter { $0.id != "other" }) { subject in
                    subjectTile(subject)
                }
            }
            if let other = FeedbackSubject.all.first(where: { $0.id == "other" }) {
                subjectTile(other, fullWidth: true)
            }
        }
    }

    private func subjectTile(_ subject: FeedbackSubject, fullWidth: Bool = false) -> some View {
        let isSelected = viewModel.selectedSubjectID == subject.id
        return Button {
            viewModel.select(subject)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: subject.icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(LocalizedStringKey(subject.title))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.wbAmber : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Color.wbAmber : Color(.separator).opacity(0.5), lineWidth: 1)
            )
            .scaleEffect(isSelected ? 1.02 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(LocalizedStringKey(subject.title)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var customSubjectField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your topic")
                .font(.subheadline.weight(.semibold))
            TextField("Briefly describe your topic", text: $viewModel.customSubject)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Custom subject")
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Name")
                .font(.subheadline.weight(.semibold))
            TextField("Your name", text: $viewModel.name)
                .textContentType(.name)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .name)
                .accessibilityLabel("Your name")
        }
    }

    private var emailField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Email")
                .font(.subheadline.weight(.semibold))
            TextField("yourname@example.com", text: $viewModel.email)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .email)
                .accessibilityLabel("Your email")
            if !viewModel.email.isEmpty && !viewModel.isEmailValid {
                Text("Enter a valid email address.")
                    .font(.caption)
                    .foregroundStyle(Color.wbError)
            }
        }
    }

    private var messageField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Message")
                .font(.subheadline.weight(.semibold))
            ZStack(alignment: .topLeading) {
                if viewModel.message.isEmpty {
                    Text("Tell us what's on your mind...")
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 9)
                        .allowsHitTesting(false)
                }
                TextEditor(text: Binding(get: { viewModel.message }, set: { newValue in
                    viewModel.message = String(newValue.prefix(viewModel.messageLimit))
                }))
                .frame(minHeight: 130)
                .scrollContentBackground(.hidden)
                .padding(4)
                .focused($focusedField, equals: .message)
                .accessibilityLabel("Your message")
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color(.separator).opacity(0.5), lineWidth: 1)
            )
            HStack {
                Spacer()
                Text("\(viewModel.message.count) / \(viewModel.messageLimit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var submitButton: some View {
        VStack(spacing: 10) {
            if let error = viewModel.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(error)
                        .font(.footnote)
                    Spacer()
                }
                .foregroundStyle(Color.wbError)
                .padding(12)
                .background(Color.wbError.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Button {
                Task { await viewModel.submit() }
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isSending {
                        ProgressView()
                            .tint(.white)
                    }
                    Text(viewModel.isSending ? "Sending..." : "Submit")
                }
            }
            .buttonStyle(WBPrimaryButtonStyle())
            .disabled(!viewModel.canSubmit)
            .opacity(viewModel.canSubmit ? 1 : 0.5)
            .accessibilityLabel("Submit feedback")
        }
    }

    private var privacyMicrocopy: some View {
        Text("We only use your email to respond to this feedback.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, 12)
    }
}
