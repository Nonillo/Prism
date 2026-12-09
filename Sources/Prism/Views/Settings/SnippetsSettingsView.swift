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
        HStack(spacing: 0) {
            foldersColumn
                .frame(width: 190)
            Divider()
            snippetsColumn
                .frame(width: 230)
            Divider()
            editor
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            if selectedFolderID == nil { selectedFolderID = store.folders.first?.id }
            if selectedSnippetID == nil { selectedSnippetID = selectedFolder?.sortedSnippets.first?.id }
        }
    }

    // MARK: Carpetas

    private var foldersColumn: some View {
        VStack(spacing: 0) {
            columnHeader("Carpetas")
            List(selection: $selectedFolderID) {
                ForEach(store.folders) { folder in
                    Label {
                        HStack {
                            Text(folder.name.isEmpty ? "Sin nombre" : folder.name)
                            Spacer()
                            Text("\(folder.snippets.count)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: folder.symbol)
                            .foregroundStyle(Preferences.shared.accent.color)
                    }
                    .tag(folder.id)
                    .contextMenu {
                        Button("Eliminar carpeta", role: .destructive) { deleteFolder(folder) }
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
                            Text(snippet.title.isEmpty ? "Sin título" : snippet.title)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Text(snippet.content.isEmpty ? "Vacío" : snippet.content.replacingOccurrences(of: "\n", with: " "))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 3)
                        .tag(snippet.id)
                        .contextMenu {
                            Button("Eliminar snippet", role: .destructive) { deleteSnippet(snippet) }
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
                placeholder(symbol: "folder.badge.plus", text: "Crea una carpeta para empezar")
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
                        ? "Sin carpeta seleccionada" : "Selecciona o crea un snippet")
        }
    }

    // MARK: Utilidades

    private func columnHeader(_ title: String) -> some View {
        Text(title.uppercased())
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

    private func placeholder(symbol: String, text: String) -> some View {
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
        TextField("Nombre de la carpeta", text: $folder.name)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 13, weight: .semibold))
            .onChange(of: folder.name) { DataStore.shared.snippetsChanged() }
    }
}

private struct SnippetEditor: View {
    @Bindable var snippet: Snippet

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Título", text: $snippet.title)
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
                Text("\(snippet.content.count) caracteres")
                Spacer()
                Button {
                    PasteService.write(text: snippet.content)
                } label: {
                    Label("Copiar", systemImage: "doc.on.doc")
                }
                .buttonStyle(.glass)
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(20)
    }
}
