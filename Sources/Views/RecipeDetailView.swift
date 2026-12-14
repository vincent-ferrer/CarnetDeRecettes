import SwiftUI

struct RecipeDetailView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss
    let recipeID: UUID

    @State private var editing = false
    @State private var cooking = false
    @State private var confirmDelete = false
    @State private var pdfItem: IdentifiableURL?
    @State private var errorMessage: String?
    @State private var servingsOverride: Int?
    @State private var showServingsInput = false
    @State private var servingsInput = ""

    private var recipe: Recipe? {
        store.recipes.first { $0.id == recipeID }
    }

    var body: some View {
        Group {
            if let r = recipe {
                content(r)
            } else {
                ContentUnavailableView("Recette introuvable", systemImage: "questionmark.folder")
            }
        }
        .screenBackground()
    }

    @ViewBuilder
    private func content(_ r: Recipe) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let img = store.photoImage(for: r) {
                    // La photo est dessinée en surimpression d'un cadre de taille fixe :
                    // ainsi elle ne peut plus élargir la page et supprimer les marges.
                    Color.clear
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .overlay {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                }
                Text(r.title)
                    .font(Theme.serif(30, .semibold))
                    .foregroundStyle(Theme.ink)
                metaCard(r)
                tagsRow(r)
                if !r.ingredients.isEmpty { ingredientsSection(r) }
                if !r.steps.isEmpty { stepsSection(r) }
                if !r.notes.trimmed.isEmpty { notesSection(r) }
                idRow(r)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .navigationTitle(r.category)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    store.toggleFavorite(r)
                } label: {
                    Image(systemName: r.isFavorite ? "star.fill" : "star")
                }
                Menu {
                    Button { editing = true } label: { Label("Modifier", systemImage: "pencil") }
                    Button { exportPDF(r) } label: { Label("Exporter en PDF", systemImage: "square.and.arrow.up") }
                    Button { store.duplicate(r) } label: { Label("Dupliquer", systemImage: "plus.square.on.square") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Supprimer", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                cooking = true
            } label: {
                Text("Cuisiner")
                    .font(.headline)
                    .foregroundStyle(Theme.onSage)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
            .disabled(r.steps.isEmpty)
        }
        .sheet(isPresented: $editing) { RecipeEditView(recipe: r) }
        .fullScreenCover(isPresented: $cooking) { CookingView(recipeID: r.id, initialServings: servingsOverride) }
        .alert("Nombre de \(ServingUnit.label(r.servingsUnit, count: 2))", isPresented: $showServingsInput) {
            TextField("Quantité", text: $servingsInput)
                .keyboardType(.numberPad)
            Button("Valider") {
                if let v = Int(servingsInput.trimmed), v >= 1, v <= 999 {
                    servingsOverride = (v == r.servings) ? nil : v
                }
            }
            Button("Annuler", role: .cancel) {}
        }
        .sheet(item: $pdfItem) { item in PDFPreviewScreen(url: item.url) }
        .confirmationDialog("Supprimer cette recette ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                store.delete(r)
                dismiss()
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Cette action est définitive. Pensez à faire une sauvegarde.")
        }
        .alert("Export impossible", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func exportPDF(_ r: Recipe) {
        if let url = store.exportPDF([r]) {
            pdfItem = IdentifiableURL(url: url)
        } else {
            errorMessage = "Le PDF n’a pas pu être créé."
        }
    }

    private func metaCard(_ r: Recipe) -> some View {
        HStack {
            metaItem("\(r.servings)", ServingUnit.label(r.servingsUnit, count: r.servings))
            metaItem(durationText(r.prepMinutes), "préparation")
            metaItem(durationText(r.cookMinutes), "cuisson")
        }
        .padding(.vertical, 12)
        .glassCard()
    }

    private func metaItem(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(Theme.ink)
            Text(label).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func tagsRow(_ r: Recipe) -> some View {
        if !r.tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(r.tags, id: \.self) { t in
                        Text(t)
                            .font(.footnote)
                            .foregroundStyle(Theme.sageText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Theme.sage.opacity(0.18)))
                    }
                }
            }
        }
    }

    private func ingredientsSection(_ r: Recipe) -> some View {
        let current = servingsOverride ?? r.servings
        let factor = r.servings > 0 ? Double(current) / Double(r.servings) : 1.0
        return VStack(alignment: .leading, spacing: 8) {
            Text("Ingrédients").font(Theme.serif(20, .semibold)).foregroundStyle(Theme.ink)
            HStack(spacing: 4) {
                Button {
                    servingsOverride = max(1, current - 1)
                } label: {
                    Image(systemName: "minus").frame(width: 40, height: 40)
                }
                .accessibilityLabel("Une portion de moins")
                Button {
                    servingsInput = "\(current)"
                    showServingsInput = true
                } label: {
                    Text("\(current) \(ServingUnit.label(r.servingsUnit, count: current))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(minWidth: 96)
                }
                .accessibilityLabel("Choisir le nombre de portions")
                Button {
                    servingsOverride = min(999, current + 1)
                } label: {
                    Image(systemName: "plus").frame(width: 40, height: 40)
                }
                .accessibilityLabel("Une portion de plus")
                if current != r.servings {
                    Button {
                        servingsOverride = nil
                    } label: {
                        Image(systemName: "arrow.counterclockwise").frame(width: 40, height: 40)
                    }
                    .accessibilityLabel("Revenir aux quantités de la recette")
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
            .glassCard(24)
            if current != r.servings {
                Text("Quantités recalculées pour \(current) \(ServingUnit.label(r.servingsUnit, count: current)). Le PDF exporté garde la recette d’origine (\(r.servingsText)).")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            VStack(spacing: 0) {
                ForEach(r.ingredients) { ing in
                    HStack {
                        Text(ing.name).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(ing.display(factor: factor)).foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 10)
                    Divider()
                }
            }
        }
    }

    private func stepsSection(_ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Préparation").font(Theme.serif(20, .semibold)).foregroundStyle(Theme.ink)
            ForEach(Array(r.steps.enumerated()), id: \.element.id) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.onSage)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Theme.sage))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(step.text).foregroundStyle(Theme.ink)
                        if let m = step.timerMinutes {
                            Label(durationText(m), systemImage: "timer")
                                .font(.footnote)
                                .foregroundStyle(Theme.clay)
                        }
                    }
                }
            }
        }
    }

    private func notesSection(_ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes").font(Theme.serif(20, .semibold)).foregroundStyle(Theme.ink)
            Text(r.notes)
                .foregroundStyle(Theme.ink)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(16)
        }
    }

    private func idRow(_ r: Recipe) -> some View {
        HStack {
            Spacer()
            Button {
                UIPasteboard.general.string = r.id.uuidString
            } label: {
                Label("ID \(r.shortID)", systemImage: "doc.on.doc")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.muted)
            }
            .accessibilityLabel("Copier l’identifiant de la recette")
        }
    }
}
