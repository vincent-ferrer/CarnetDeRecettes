import SwiftUI

struct RecipeListView: View {
    @EnvironmentObject private var store: RecipeStore
    let favoritesOnly: Bool

    @State private var query = ""
    @State private var categoryFilter: String? = nil
    @State private var tagFilter: String? = nil
    @State private var showingNew = false
    @State private var selecting = false
    @State private var selected = Set<UUID>()
    @State private var pdfItem: IdentifiableURL?
    @State private var errorMessage: String?

    private var filtered: [Recipe] {
        var list = store.recipes
        if favoritesOnly { list = list.filter { $0.isFavorite } }
        if let c = categoryFilter { list = list.filter { $0.category == c } }
        if let t = tagFilter { list = list.filter { $0.tags.contains(t) } }
        list = list.filter { $0.matches(query: query) }
        return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    filterBar
                    if filtered.isEmpty {
                        emptyView
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(filtered) { recipe in
                                row(for: recipe)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle(favoritesOnly ? "Favoris" : "Mes recettes")
            .navigationDestination(for: UUID.self) { id in
                RecipeDetailView(recipeID: id)
            }
            .searchable(text: $query, prompt: "Nom, ingrédients ou ID…")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if selecting {
                        Button("Terminé") {
                            selecting = false
                            selected = []
                        }
                    } else {
                        Button {
                            showingNew = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        Menu {
                            Button {
                                selecting = true
                            } label: {
                                Label("Exporter en PDF…", systemImage: "square.and.arrow.up")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if selecting { exportBar }
            }
            .sheet(isPresented: $showingNew) {
                RecipeEditView(recipe: nil)
            }
            .sheet(item: $pdfItem) { item in
                PDFPreviewScreen(url: item.url)
            }
            .alert("Export impossible", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private func row(for recipe: Recipe) -> some View {
        if selecting {
            Button {
                if selected.contains(recipe.id) { selected.remove(recipe.id) } else { selected.insert(recipe.id) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: selected.contains(recipe.id) ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(Theme.sage)
                    RecipeRow(recipe: recipe)
                }
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: recipe.id) {
                RecipeRow(recipe: recipe)
            }
            .buttonStyle(.plain)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Toutes", active: categoryFilter == nil) { categoryFilter = nil }
                ForEach(store.categories, id: \.self) { c in
                    chip(c, active: categoryFilter == c) {
                        categoryFilter = (categoryFilter == c) ? nil : c
                    }
                }
                if !store.allTags.isEmpty {
                    Menu {
                        Button("Toutes les étiquettes") { tagFilter = nil }
                        ForEach(store.allTags, id: \.self) { t in
                            Button(t) { tagFilter = t }
                        }
                    } label: {
                        Label(tagFilter ?? "Étiquettes", systemImage: "tag")
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.glass)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        if active {
            Button(action: action) {
                Text(title).font(.subheadline).foregroundStyle(Theme.onSage)
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
        } else {
            Button(action: action) {
                Text(title).font(.subheadline).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12).padding(.vertical, 8)
            }
            .buttonStyle(.glass)
        }
    }

    private var emptyView: some View {
        ContentUnavailableView(
            favoritesOnly ? "Aucun favori" : "Aucune recette",
            systemImage: favoritesOnly ? "star" : "book",
            description: Text(favoritesOnly ? "Touchez l’étoile d’une recette pour la retrouver ici." : "Touchez + pour écrire votre première recette.")
        )
        .padding(.top, 40)
    }

    private var exportBar: some View {
        HStack(spacing: 12) {
            Button("Tout sélectionner") {
                selected = Set(filtered.map { $0.id })
            }
            .buttonStyle(.glass)
            Button {
                exportSelected()
            } label: {
                Text("Exporter (\(selected.count))")
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Theme.onSage)
            }
            .buttonStyle(.glassProminent)
            .disabled(selected.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func exportSelected() {
        let list = store.recipes.filter { selected.contains($0.id) }
        if let url = store.exportPDF(list) {
            pdfItem = IdentifiableURL(url: url)
            selecting = false
            selected = []
        } else {
            errorMessage = "Le PDF n’a pas pu être créé."
        }
    }
}

struct RecipeRow: View {
    @EnvironmentObject private var store: RecipeStore
    let recipe: Recipe

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 2) {
                Text(recipe.title)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(recipe.metaLine)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            if recipe.isFavorite {
                Image(systemName: "star.fill").foregroundStyle(Theme.clay)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let img = store.photoImage(for: recipe) {
            Color.clear
                .frame(width: 52, height: 52)
                .overlay {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.sage.opacity(0.18))
                .frame(width: 52, height: 52)
                .overlay(Image(systemName: "fork.knife").foregroundStyle(Theme.sageText))
        }
    }
}
