import SwiftUI

struct WordBankView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var showingAddWord = false
    @State private var showingImportSheet = false
    @State private var expandedWordID: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar
                    .padding(.vertical, 8)
                    .background(Color(.systemGroupedBackground))

                List {
                    if viewModel.filteredWords.isEmpty {
                        ContentUnavailableView(
                            "לא נמצאו מילים",
                            systemImage: "magnifyingglass",
                            description: Text("נסה לשנות את הסינון או להוסיף מילים חדשות משלך.")
                        )
                    } else {
                        ForEach(viewModel.filteredWords) { word in
                            wordRow(word)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    if word.isCustom {
                                        Button(role: .destructive) {
                                            viewModel.deleteCustomWord(id: word.id)
                                        } label: {
                                            Label("מחק", systemImage: "trash")
                                        }
                                    }
                                }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("מאגר מילים (\(viewModel.filteredWords.count))")
            .searchable(text: $viewModel.searchQuery, prompt: "חיפוש באנגלית או בעברית")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            showingAddWord = true
                        } label: {
                            Label("הוספת מילה ידנית", systemImage: "plus")
                        }
                        Button {
                            showingImportSheet = true
                        } label: {
                            Label("ייבוא רשימה / CSV", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingAddWord) {
                AddWordSheet(viewModel: viewModel)
            }
            .sheet(isPresented: $showingImportSheet) {
                ImportWordsSheet(viewModel: viewModel)
            }
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(WordBankFilter.allCases) { filter in
                    let isSelected = viewModel.selectedBankFilter == filter
                    Button {
                        viewModel.selectedBankFilter = filter
                    } label: {
                        Text(filter.title)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
                            )
                            .foregroundStyle(isSelected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func wordRow(_ word: VocabWord) -> some View {
        let progress = viewModel.progressMap[word.id]
        let isFavorite = progress?.isFavorite == true
        let isExpanded = expandedWordID == word.id

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(word.english)
                            .font(.headline)
                        Text(word.deck.badgeLabel)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Color.accentColor.opacity(0.12))
                            )
                            .foregroundStyle(Color.accentColor)

                        if progress?.isWeak == true {
                            Text("חלשה")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.orange.opacity(0.18)))
                                .foregroundStyle(.orange)
                        } else if progress?.isMastered == true {
                            Text("נשלטת")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.green.opacity(0.18)))
                                .foregroundStyle(.green)
                        }
                    }

                    Text(word.hebrew)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    viewModel.toggleFavorite(wordID: word.id)
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(isFavorite ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
            }

            if isExpanded && !word.example.isEmpty {
                Text(word.example)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !word.example.isEmpty {
                withAnimation(.easeInOut(duration: 0.2)) {
                    expandedWordID = isExpanded ? nil : word.id
                }
            }
        }
    }
}
