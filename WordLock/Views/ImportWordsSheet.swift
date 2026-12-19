import SwiftUI
import UniformTypeIdentifiers

struct ImportWordsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel

    @State private var rawText = ""
    @State private var showingFileImporter = false
    @State private var importResultMessage: String?

    private var parsedCount: Int {
        VocabRepository.parseWordPairs(from: rawText).count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("הדבקת רשימת מילים") {
                    Text("שורה לכל מילה בפורמט: מילה באנגלית, תרגום בעברית (אפשר להפריד עם פסיק, נקודה-פסיק, מקף או טאב).")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $rawText)
                        .frame(minHeight: 170)
                        .font(.body)
                }

                Section {
                    Button {
                        showingFileImporter = true
                    } label: {
                        Label("טעינה מקובץ CSV או TXT", systemImage: "doc.badge.plus")
                    }
                }

                if parsedCount > 0 {
                    Section {
                        Text("זוהו \(parsedCount) זוגות מילים תקינים לייבוא.")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.green)
                    }
                }

                if let result = importResultMessage {
                    Section {
                        Text(result)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("ייבוא מילים")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("סגירה") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("ייבוא") {
                        let added = viewModel.importWords(fromText: rawText)
                        if added > 0 {
                            dismiss()
                        } else {
                            importResultMessage = "לא נוספו מילים חדשות (ייתכן שכל המילים כבר קיימות במאגר)."
                        }
                    }
                    .disabled(parsedCount == 0)
                }
            }
            .fileImporter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer {
                    if scoped {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                if let fileText = try? String(contentsOf: url, encoding: .utf8) {
                    rawText = fileText
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
