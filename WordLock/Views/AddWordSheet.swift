import SwiftUI

struct AddWordSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel

    @State private var english = ""
    @State private var hebrew = ""
    @State private var example = ""
    @State private var duplicateError = false

    private var canSave: Bool {
        !english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !hebrew.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("מילה חדשה") {
                    TextField("מילה באנגלית (למשל: Accurate)", text: $english)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()

                    TextField("תרגום קצר בעברית (למשל: מדויק)", text: $hebrew)

                    TextField("משפט דוגמה באנגלית (אופציונלי)", text: $example)
                        .autocorrectionDisabled()
                }

                if duplicateError {
                    Section {
                        Text("המילה כבר קיימת במאגר.")
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("הוספת מילה")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("ביטול") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("שמירה") {
                        if viewModel.addCustomWord(english: english, hebrew: hebrew, example: example) {
                            dismiss()
                        } else {
                            duplicateError = true
                        }
                    }
                    .disabled(!canSave)
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
