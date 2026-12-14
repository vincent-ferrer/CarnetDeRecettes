import SwiftUI
import PhotosUI

struct RecipeEditView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Recipe
    @State private var photoItem: PhotosPickerItem?
    @State private var newPhotoData: Data?
    @State private var removePhoto = false
    @State private var showNewCategory = false
    @State private var newCategoryName = ""
    @State private var newTag = ""
    @State private var showNewUnit = false
    @State private var newUnitName = ""
    private let isNew: Bool

    private let baseUnits = ["", "g", "kg", "ml", "cl", "l", "c. à café", "c. à soupe", "tasse", "pincée", "gousse(s)", "tranche(s)", "pièce(s)", "bouquet", "sachet"]

    init(recipe: Recipe?) {
        _draft = State(initialValue: recipe ?? Recipe())
        isNew = (recipe == nil)
    }

    private var canSave: Bool {
        !draft.title.trimmed.isEmpty && !draft.category.isEmpty
    }

    private var unitChoices: [String] {
        store.servingUnits.contains(draft.servingsUnit) ? store.servingUnits : store.servingUnits + [draft.servingsUnit]
    }

    private var currentImage: UIImage? {
        if removePhoto { return nil }
        if let d = newPhotoData { return UIImage(data: d) }
        if let f = draft.photoFile { return store.photoImage(file: f) }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                photoSection
                Section("Titre") {
                    TextField("Nom de la recette", text: $draft.title)
                }
                Section {
                    Picker("Catégorie", selection: $draft.category) {
                        Text("Choisir…").tag("")
                        ForEach(store.categories, id: \.self) { c in
                            Text(c).tag(c)
                        }
                    }
                    Button("Nouvelle catégorie…") { showNewCategory = true }
                } header: {
                    Text("Catégorie (obligatoire)")
                }
                Section {
                    NumberStepperRow(title: "Quantité", value: $draft.servings, range: 1...999)
                    Picker("Unité", selection: $draft.servingsUnit) {
                        ForEach(unitChoices, id: \.self) { u in
                            Text(u).tag(u)
                        }
                    }
                    Button("Nouvelle unité…") { showNewUnit = true }
                } header: {
                    Text("Portions")
                } footer: {
                    Text("Les quantités des ingrédients correspondent à ces portions. Le PDF utilise toujours cette valeur de référence.")
                }
                Section("Temps") {
                    NumberStepperRow(title: "Préparation", value: $draft.prepMinutes, range: 0...1440, step: 5, suffix: "min")
                    NumberStepperRow(title: "Cuisson", value: $draft.cookMinutes, range: 0...1440, step: 5, suffix: "min")
                }
                ingredientsSection
                stepsSection
                tagsSection
                Section("Notes") {
                    TextField("Astuces, variantes, conservation…", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle(isNew ? "Nouvelle recette" : "Modifier la recette")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    EditButton()
                    Button("Enregistrer") { save() }
                        .disabled(!canSave)
                }
            }
            .alert("Nouvelle catégorie", isPresented: $showNewCategory) {
                TextField("Nom", text: $newCategoryName)
                Button("Ajouter") {
                    let n = newCategoryName.trimmed
                    if !n.isEmpty {
                        store.addCategory(n)
                        if let existing = store.categories.first(where: { $0.folded == n.folded }) {
                            draft.category = existing
                        }
                    }
                    newCategoryName = ""
                }
                Button("Annuler", role: .cancel) { newCategoryName = "" }
            }
            .alert("Nouvelle unité de portions", isPresented: $showNewUnit) {
                TextField("Ex. : biscuit (au singulier)", text: $newUnitName)
                Button("Ajouter") {
                    let n = newUnitName.trimmed
                    if !n.isEmpty {
                        store.ensureServingUnit(n)
                        store.save()
                        if let existing = store.servingUnits.first(where: { $0.folded == n.folded }) {
                            draft.servingsUnit = existing
                        }
                    }
                    newUnitName = ""
                }
                Button("Annuler", role: .cancel) { newUnitName = "" }
            }
            .onChange(of: photoItem) { _, item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        newPhotoData = data
                        removePhoto = false
                    }
                }
            }
        }
    }

    private var photoSection: some View {
        Section("Photo") {
            if let img = currentImage {
                Color.clear
                    .frame(height: 170)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .listRowInsets(EdgeInsets())
            }
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(currentImage == nil ? "Ajouter une photo" : "Changer la photo", systemImage: "photo")
            }
            if currentImage != nil {
                Button("Retirer la photo", role: .destructive) {
                    removePhoto = true
                    newPhotoData = nil
                    photoItem = nil
                }
            }
        }
    }

    private var ingredientsSection: some View {
        Section("Ingrédients") {
            ForEach($draft.ingredients) { $ing in
                HStack(spacing: 8) {
                    TextField("Qté", text: $ing.quantity)
                        .keyboardType(.numbersAndPunctuation)
                        .frame(width: 56)
                    Picker("Unité", selection: $ing.unit) {
                        ForEach(unitOptions(for: ing.unit), id: \.self) { u in
                            Text(u.isEmpty ? "—" : u).tag(u)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    TextField("Ingrédient", text: $ing.name)
                }
            }
            .onDelete { draft.ingredients.remove(atOffsets: $0) }
            .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
            Button {
                draft.ingredients.append(Ingredient())
            } label: {
                Label("Ajouter un ingrédient", systemImage: "plus")
            }
        }
    }

    private func unitOptions(for current: String) -> [String] {
        baseUnits.contains(current) ? baseUnits : baseUnits + [current]
    }

    private var stepsSection: some View {
        Section("Étapes") {
            ForEach($draft.steps) { $step in
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Décrivez l’étape", text: $step.text, axis: .vertical)
                    Toggle("Minuteur", isOn: Binding(
                        get: { step.timerMinutes != nil },
                        set: { newValue in $step.wrappedValue.timerMinutes = newValue ? 10 : nil }
                    ))
                    if let m = step.timerMinutes {
                        Stepper("Durée : \(durationText(m))", value: Binding(
                            get: { m },
                            set: { newValue in $step.wrappedValue.timerMinutes = newValue }
                        ), in: 1...600)
                    }
                }
            }
            .onDelete { draft.steps.remove(atOffsets: $0) }
            .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
            Button {
                draft.steps.append(RecipeStep())
            } label: {
                Label("Ajouter une étape", systemImage: "plus")
            }
        }
    }

    private var tagsSection: some View {
        Section("Étiquettes") {
            if !draft.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(draft.tags, id: \.self) { t in
                            Button {
                                draft.tags.removeAll { $0 == t }
                            } label: {
                                Label(t, systemImage: "xmark.circle.fill")
                                    .font(.footnote)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.sage.opacity(0.18)))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            HStack {
                TextField("Ajouter une étiquette", text: $newTag)
                    .onSubmit { addTag() }
                Button("Ajouter") { addTag() }
                    .buttonStyle(.borderless)
                    .disabled(newTag.trimmed.isEmpty)
            }
            let suggestions = store.allTags.filter { !draft.tags.contains($0) }
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { t in
                            Button("+ \(t)") { draft.tags.append(t) }
                                .font(.footnote)
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }

    private func addTag() {
        let t = newTag.trimmed
        if !t.isEmpty && !draft.tags.contains(t) { draft.tags.append(t) }
        newTag = ""
    }

    private func save() {
        var r = draft
        r.title = r.title.trimmed
        r.ingredients = r.ingredients.filter { !$0.name.trimmed.isEmpty }
        r.steps = r.steps.filter { !$0.text.trimmed.isEmpty }
        let oldFile = r.photoFile
        if removePhoto { r.photoFile = nil }
        if let data = newPhotoData, let file = store.savePhoto(data) { r.photoFile = file }
        store.upsert(r)
        if oldFile != r.photoFile { store.removePhotoIfUnused(oldFile) }
        dismiss()
    }
}
