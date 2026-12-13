import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: RecipeStore
    @AppStorage("appearance") private var appearance = "auto"
    @State private var shareItem: IdentifiableURL?
    @State private var importing = false
    @State private var analysis: ImportAnalysis?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Apparence", selection: $appearance) {
                        Text("Automatique").tag("auto")
                        Text("Clair").tag("light")
                        Text("Sombre").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }
                Section("Organisation") {
                    NavigationLink("Catégories") { CategoriesView() }
                    NavigationLink("Étiquettes") { TagsView() }
                    NavigationLink("Unités de portions") { ServingUnitsView() }
                }
                Section {
                    Button {
                        exportBackup()
                    } label: {
                        Label("Exporter une sauvegarde", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importing = true
                    } label: {
                        Label("Importer une sauvegarde", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Sauvegarde")
                } footer: {
                    Text("Le fichier exporté peut être réimporté tel quel, par exemple sur un nouveau téléphone. Faites des sauvegardes régulières.")
                }
                Section("À propos") {
                    LabeledContent("Version", value: appVersion)
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Réglages")
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
                handleImport(result)
            }
            .sheet(item: $analysis) { a in
                ImportReviewView(analysis: a) { text in message = text }
            }
            .alert("Sauvegarde", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (compilation \(b))"
    }

    private func exportBackup() {
        do {
            let data = try store.backupData()
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Carnet-de-recettes-\(f.string(from: Date())).json")
            try data.write(to: url, options: .atomic)
            shareItem = IdentifiableURL(url: url)
        } catch {
            message = "L’export a échoué."
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            message = "Impossible d’ouvrir le fichier : \(error.localizedDescription)"
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                analysis = try store.analyze(data: data)
            } catch {
                message = "Ce fichier n’est pas une sauvegarde valide."
            }
        }
    }
}

struct CategoriesView: View {
    @EnvironmentObject private var store: RecipeStore
    @State private var addingNew = false
    @State private var newName = ""
    @State private var renaming: String?
    @State private var renameText = ""
    @State private var deleting: String?

    var body: some View {
        List {
            ForEach(store.categories, id: \.self) { c in
                HStack {
                    Text(c).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(store.recipes.filter { $0.category == c }.count)")
                        .foregroundStyle(Theme.muted)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    renaming = c
                    renameText = c
                }
                .swipeActions {
                    if store.categories.count > 1 {
                        Button("Supprimer", role: .destructive) { deleting = c }
                    }
                }
            }
            Button("Ajouter une catégorie") { addingNew = true }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Catégories")
        .alert("Nouvelle catégorie", isPresented: $addingNew) {
            TextField("Nom", text: $newName)
            Button("Ajouter") {
                store.addCategory(newName)
                newName = ""
            }
            Button("Annuler", role: .cancel) { newName = "" }
        }
        .alert("Renommer la catégorie", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nom", text: $renameText)
            Button("Enregistrer") {
                if let old = renaming { store.renameCategory(old, to: renameText) }
                renaming = nil
            }
            Button("Annuler", role: .cancel) { renaming = nil }
        }
        .confirmationDialog("Déplacer les recettes vers…", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            ForEach(store.categories.filter { $0 != deleting }, id: \.self) { target in
                Button(target) {
                    if let d = deleting { store.deleteCategory(d, moveTo: target) }
                    deleting = nil
                }
            }
            Button("Annuler", role: .cancel) { deleting = nil }
        } message: {
            Text("La catégorie est obligatoire : choisissez où déplacer ses recettes avant de la supprimer.")
        }
    }
}

struct ServingUnitsView: View {
    @EnvironmentObject private var store: RecipeStore
    @State private var addingNew = false
    @State private var newName = ""
    @State private var renaming: String?
    @State private var renameText = ""
    @State private var deleting: String?

    private func count(_ u: String) -> Int {
        store.recipes.filter { $0.servingsUnit == u }.count
    }

    private func requestDelete(_ u: String) {
        if count(u) == 0 {
            if let target = store.servingUnits.first(where: { $0 != u }) {
                store.deleteServingUnit(u, moveTo: target)
            }
        } else {
            deleting = u
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(store.servingUnits, id: \.self) { u in
                    HStack {
                        Text(u).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(count(u))").foregroundStyle(Theme.muted)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        renaming = u
                        renameText = u
                    }
                    .swipeActions {
                        if store.servingUnits.count > 1 {
                            Button("Supprimer", role: .destructive) { requestDelete(u) }
                        }
                    }
                }
                Button("Ajouter une unité") { addingNew = true }
            } footer: {
                Text("Écrivez les unités au singulier (personne, part, biscuit…) : un « s » est ajouté automatiquement au pluriel.")
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Unités de portions")
        .alert("Nouvelle unité", isPresented: $addingNew) {
            TextField("Nom", text: $newName)
            Button("Ajouter") {
                store.addServingUnit(newName)
                newName = ""
            }
            Button("Annuler", role: .cancel) { newName = "" }
        }
        .alert("Renommer l’unité", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nom", text: $renameText)
            Button("Enregistrer") {
                if let old = renaming { store.renameServingUnit(old, to: renameText) }
                renaming = nil
            }
            Button("Annuler", role: .cancel) { renaming = nil }
        }
        .confirmationDialog("Déplacer les recettes vers…", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            ForEach(store.servingUnits.filter { $0 != deleting }, id: \.self) { target in
                Button(target) {
                    if let d = deleting { store.deleteServingUnit(d, moveTo: target) }
                    deleting = nil
                }
            }
            Button("Annuler", role: .cancel) { deleting = nil }
        } message: {
            Text("Cette unité est utilisée par des recettes : choisissez celle qui la remplace.")
        }
    }
}

struct TagsView: View {
    @EnvironmentObject private var store: RecipeStore
    @State private var renaming: String?
    @State private var renameText = ""

    var body: some View {
        List {
            if store.allTags.isEmpty {
                Text("Aucune étiquette pour le moment. Ajoutez-en depuis la fiche d’une recette.")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(store.allTags, id: \.self) { t in
                HStack {
                    Text(t).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(store.recipes.filter { $0.tags.contains(t) }.count)")
                        .foregroundStyle(Theme.muted)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    renaming = t
                    renameText = t
                }
                .swipeActions {
                    Button("Supprimer", role: .destructive) { store.deleteTag(t) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Étiquettes")
        .alert("Renommer l’étiquette", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nom", text: $renameText)
            Button("Enregistrer") {
                if let old = renaming { store.renameTag(old, to: renameText) }
                renaming = nil
            }
            Button("Annuler", role: .cancel) { renaming = nil }
        }
    }
}

struct ImportReviewView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss
    let analysis: ImportAnalysis
    let onDone: (String) -> Void

    @State private var conflictChoices: [UUID: ConflictChoice] = [:]
    @State private var duplicateChoices: [UUID: DuplicateChoice] = [:]

    private var remaining: Int {
        (analysis.conflicts.count - conflictChoices.count) + (analysis.possibleDuplicates.count - duplicateChoices.count)
    }

    private var hasDecisions: Bool {
        !analysis.conflicts.isEmpty || !analysis.possibleDuplicates.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text(summaryText)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()
                    ForEach(analysis.conflicts) { c in conflictCard(c) }
                    ForEach(analysis.possibleDuplicates) { d in duplicateCard(d) }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .screenBackground()
            .navigationTitle(hasDecisions ? "Conflits d’import" : "Importer")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button("Annuler") { dismiss() }
                        .buttonStyle(.glass)
                    Button {
                        let text = store.apply(analysis, conflictChoices: conflictChoices, duplicateChoices: duplicateChoices)
                        dismiss()
                        onDone(text)
                    } label: {
                        Text(remaining > 0 ? "Terminer · \(remaining) choix restant(s)" : (hasDecisions ? "Terminer l’import" : "Importer"))
                            .font(.headline)
                            .foregroundStyle(Theme.onSage)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(remaining > 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
    }

    private var summaryText: String {
        var parts = ["\(analysis.added.count) recette(s) nouvelle(s) ajoutée(s)", "\(analysis.identicalCount) identique(s) ignorée(s)"]
        if !analysis.conflicts.isEmpty { parts.append("\(analysis.conflicts.count) en conflit") }
        if !analysis.possibleDuplicates.isEmpty { parts.append("\(analysis.possibleDuplicates.count) doublon(s) possible(s)") }
        return parts.joined(separator: " · ")
    }

    private func dateString(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.abbreviated).year())
    }

    private func conflictCard(_ c: ImportConflict) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(c.local.title).font(.headline).foregroundStyle(Theme.ink)
            Text(c.differences.isEmpty ? "Contenu modifié" : "Modifié : " + c.differences.joined(separator: ", "))
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            HStack(spacing: 8) {
                optionButton(title: "Version de l’app", subtitle: "Modifiée le " + dateString(c.local.modifiedAt), selected: conflictChoices[c.id] == .keepApp) {
                    conflictChoices[c.id] = .keepApp
                }
                optionButton(title: "Version du fichier", subtitle: "Modifiée le " + dateString(c.incoming.modifiedAt), selected: conflictChoices[c.id] == .takeFile) {
                    conflictChoices[c.id] = .takeFile
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func duplicateCard(_ d: PossibleDuplicate) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(d.local.title).font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                Text("Doublon possible")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.clay)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.clay.opacity(0.15)))
            }
            Text("Même titre, identifiants différents (\(d.local.shortID) et \(d.incoming.shortID)).")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            optionButton(title: "Garder les deux recettes", subtitle: nil, selected: duplicateChoices[d.id] == .keepBoth) {
                duplicateChoices[d.id] = .keepBoth
            }
            optionButton(title: "Remplacer celle de l’app par celle du fichier", subtitle: nil, selected: duplicateChoices[d.id] == .replaceWithFile) {
                duplicateChoices[d.id] = .replaceWithFile
            }
            optionButton(title: "Ignorer celle du fichier", subtitle: nil, selected: duplicateChoices[d.id] == .ignoreFile) {
                duplicateChoices[d.id] = .ignoreFile
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func optionButton(title: String, subtitle: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                }
                if let s = subtitle {
                    Text(s).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 14).fill(selected ? Theme.sage.opacity(0.15) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? Theme.sage : Theme.muted.opacity(0.35), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
    }
}
