import SwiftUI

struct SnippetsSettingsView: View {
    @State private var selectedFolderID: UUID?
    @State private var selectedSnippetID: UUID?
    private var store: DataStore { .shared }

    private var selectedFolder: SnippetFolder? {
        store.folders.first { $0.id == selectedFolderID }
    }

    private var selectedSnippet: Snippet? {
        selectedFolder?.snippets.first { $0.id == selectedSnippetID }
    }

    var body: some View {
        let _ = store.snippetRevision
        GeometryReader { proxy in
            // Explicit column widths: the list columns shrink first so the editor keeps
            // at least ~220 pt, even at the window's minimum size.
            let total = proxy.size.width
            let folders = min(190, max(130, total * 0.26))
            let snippets = min(230, max(170, total * 0.32))
            HStack(spacing: 0) {
                foldersColumn
                    .frame(width: folders)
                Divider()
                snippetsColumn
                    .frame(width: snippets)
                Divider()
                editor
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            if selectedFolderID == nil { selectedFolderID = store.folders.first?.id }
            if selectedSnippetID == nil { selectedSnippetID = selectedFolder?.sortedSnippets.first?.id }
        }
    }

    // MARK: Folders

    private var foldersColumn: some View {
        VStack(spacing: 0) {
            columnHeader("Folders")
            List(selection: $selectedFolderID) {
                ForEach(store.folders) { folder in
                    Label {
                        HStack {
                            Text(folder.name.isEmpty ? String(localized: "Untitled") : folder.name)
                            Spacer()
                            Text(verbatim: "\(folder.snippets.count)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: folder.symbol)
                            .foregroundStyle(Preferences.shared.accent.color)
                    }
                    .tag(folder.id)
                    .contextMenu {
                        Button("Delete Folder", role: .destructive) { deleteFolder(folder) }
                    }
                }
            }
            .listStyle(.sidebar)
            .onChange(of: selectedFolderID) {
                selectedSnippetID = selectedFolder?.sortedSnippets.first?.id
            }
            columnFooter(add: {
                let folder = store.addFolder()
                selectedFolderID = folder.id
            }, remove: {
                if let folder = selectedFolder { deleteFolder(folder) }
            }, canRemove: selectedFolder != nil)
        }
    }

    private func deleteFolder(_ folder: SnippetFolder) {
        withAnimation {
            store.deleteFolder(folder)
            selectedFolderID = store.folders.first?.id
        }
    }

    // MARK: Snippets

    private var snippetsColumn: some View {
        VStack(spacing: 0) {
            if let folder = selectedFolder {
                FolderNameField(folder: folder)
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                List(selection: $selectedSnippetID) {
                    ForEach(folder.sortedSnippets) { snippet in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(snippet.title.isEmpty ? String(localized: "Untitled") : snippet.title)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Text(snippet.content.isEmpty ? String(localized: "Empty") : snippet.content.replacingOccurrences(of: "\n", with: " "))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 3)
                        .tag(snippet.id)
                        .contextMenu {
                            Button("Delete Snippet", role: .destructive) { deleteSnippet(snippet) }
                        }
                    }
                }
                .listStyle(.inset)
                columnFooter(add: {
                    let snippet = store.addSnippet(to: folder)
                    selectedSnippetID = snippet.id
                }, remove: {
                    if let snippet = selectedSnippet { deleteSnippet(snippet) }
                }, canRemove: selectedSnippet != nil)
            } else {
                placeholder(symbol: "folder.badge.plus", text: "Create a folder to get started")
            }
        }
    }

    private func deleteSnippet(_ snippet: Snippet) {
        withAnimation {
            let folder = snippet.folder
            store.deleteSnippet(snippet)
            selectedSnippetID = folder?.sortedSnippets.first?.id
        }
    }

    // MARK: Editor

    @ViewBuilder
    private var editor: some View {
        if let snippet = selectedSnippet {
            SnippetEditor(snippet: snippet)
                .id(snippet.id)
        } else {
            placeholder(symbol: "text.quote", text: selectedFolder == nil
                        ? "No folder selected" : "Select or create a snippet")
        }
    }

    // MARK: Helpers

    private func columnHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textCase(.uppercase)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 4)
    }

    private func columnFooter(add: @escaping () -> Void, remove: @escaping () -> Void, canRemove: Bool) -> some View {
        HStack(spacing: 4) {
            Button(action: add) { Image(systemName: "plus").frame(width: 16, height: 16) }
            Button(action: remove) { Image(systemName: "minus").frame(width: 16, height: 16) }
                .disabled(!canRemove)
            Spacer()
        }
        .buttonStyle(.borderless)
        .padding(8)
    }

    private func placeholder(symbol: String, text: LocalizedStringKey) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Preferences.shared.accent.gradient)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FolderNameField: View {
    @Bindable var folder: SnippetFolder

    var body: some View {
        TextField("Folder name", text: $folder.name)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 13, weight: .semibold))
            .onChange(of: folder.name) { DataStore.shared.snippetsChanged() }
    }
}

private struct SnippetEditor: View {
    @Bindable var snippet: Snippet

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Title", text: $snippet.title)
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .semibold))
                .onChange(of: snippet.title) { DataStore.shared.snippetsChanged() }

            TextEditor(text: $snippet.content)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(0.045)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1))
                .onChange(of: snippet.content) { DataStore.shared.snippetsChanged() }

            HStack {
                Text("\(snippet.content.count) characters")
                Spacer()
                Button {
                    PasteService.write(text: snippet.content)
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .buttonStyle(.glass)
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(20)
    }
}
