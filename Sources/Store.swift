import SwiftUI
import UIKit

private struct StoreData: Codable {
    var categories: [String]
    var recipes: [Recipe]
    var servingUnits: [String]?
}

enum ConflictChoice { case keepApp, takeFile }
enum DuplicateChoice { case keepBoth, replaceWithFile, ignoreFile }

struct ImportConflict: Identifiable {
    var id: UUID { incoming.id }
    let local: Recipe
    let incoming: Recipe
    let differences: [String]
}

struct PossibleDuplicate: Identifiable {
    var id: UUID { incoming.id }
    let local: Recipe
    let incoming: Recipe
}

struct ImportAnalysis: Identifiable {
    let id = UUID()
    let backup: BackupFile
    var added: [Recipe] = []
    var identicalCount = 0
    var conflicts: [ImportConflict] = []
    var possibleDuplicates: [PossibleDuplicate] = []
}

@MainActor
final class RecipeStore: ObservableObject {
    @Published var recipes: [Recipe] = []
    @Published var categories: [String] = ["Entrée", "Apéritif", "Plat", "Dessert"]
    @Published var servingUnits: [String] = ServingUnit.defaults

    private static let imageCache = NSCache<NSString, UIImage>()

    private var baseURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var dataURL: URL { baseURL.appendingPathComponent("recettes.json") }
    var photosURL: URL { baseURL.appendingPathComponent("Photos", isDirectory: true) }

    init() {
        try? FileManager.default.createDirectory(at: photosURL, withIntermediateDirectories: true)
        load()
    }

    private func makeEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    private func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func load() {
        guard let data = try? Data(contentsOf: dataURL),
              let stored = try? makeDecoder().decode(StoreData.self, from: data) else { return }
        recipes = stored.recipes
        categories = stored.categories.isEmpty ? categories : stored.categories
        if let units = stored.servingUnits, !units.isEmpty { servingUnits = units }
    }

    func save() {
        let stored = StoreData(categories: categories, recipes: recipes, servingUnits: servingUnits)
        if let data = try? makeEncoder().encode(stored) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    // MARK: - Recettes

    func upsert(_ recipe: Recipe) {
        var r = recipe
        r.modifiedAt = Date.nowTruncated
        ensureCategory(r.category)
        ensureServingUnit(r.servingsUnit)
        if let i = recipes.firstIndex(where: { $0.id == r.id }) {
            recipes[i] = r
        } else {
            recipes.append(r)
        }
        save()
    }

    func delete(_ recipe: Recipe) {
        recipes.removeAll { $0.id == recipe.id }
        removePhotoIfUnused(recipe.photoFile)
        save()
    }

    func toggleFavorite(_ recipe: Recipe) {
        guard let i = recipes.firstIndex(where: { $0.id == recipe.id }) else { return }
        recipes[i].isFavorite.toggle()
        save()
    }

    func duplicate(_ recipe: Recipe) {
        var copy = recipe
        copy.id = UUID()
        copy.title = recipe.title + " (copie)"
        copy.isFavorite = false
        copy.ingredients = recipe.ingredients.map { var i = $0; i.id = UUID(); return i }
        copy.steps = recipe.steps.map { var s = $0; s.id = UUID(); return s }
        if let f = recipe.photoFile {
            let newName = UUID().uuidString + ".jpg"
            do {
                try FileManager.default.copyItem(at: photosURL.appendingPathComponent(f), to: photosURL.appendingPathComponent(newName))
                copy.photoFile = newName
            } catch {
                copy.photoFile = nil
            }
        }
        upsert(copy)
    }

    // MARK: - Catégories et étiquettes

    var allTags: [String] {
        Array(Set(recipes.flatMap { $0.tags })).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func ensureCategory(_ name: String) {
        let n = name.trimmed
        guard !n.isEmpty, !categories.contains(n) else { return }
        categories.append(n)
    }

    func addCategory(_ name: String) {
        let n = name.trimmed
        guard !n.isEmpty, !categories.contains(where: { $0.folded == n.folded }) else { return }
        categories.append(n)
        save()
    }

    func renameCategory(_ old: String, to new: String) {
        let n = new.trimmed
        guard !n.isEmpty, let i = categories.firstIndex(of: old) else { return }
        if n != old && categories.contains(where: { $0.folded == n.folded }) { return }
        categories[i] = n
        for k in recipes.indices where recipes[k].category == old {
            recipes[k].category = n
        }
        save()
    }

    func deleteCategory(_ name: String, moveTo target: String) {
        guard categories.count > 1, name != target, categories.contains(target) else { return }
        for k in recipes.indices where recipes[k].category == name {
            recipes[k].category = target
        }
        categories.removeAll { $0 == name }
        save()
    }

    // MARK: - Unités de portions

    func ensureServingUnit(_ name: String) {
        let n = name.trimmed
        guard !n.isEmpty, !servingUnits.contains(where: { $0.folded == n.folded }) else { return }
        servingUnits.append(n)
    }

    func addServingUnit(_ name: String) {
        ensureServingUnit(name)
        save()
    }

    func renameServingUnit(_ old: String, to new: String) {
        let n = new.trimmed
        guard !n.isEmpty, let i = servingUnits.firstIndex(of: old) else { return }
        if n != old && servingUnits.contains(where: { $0.folded == n.folded }) { return }
        servingUnits[i] = n
        for k in recipes.indices where recipes[k].servingsUnit == old {
            recipes[k].servingsUnit = n
        }
        save()
    }

    func deleteServingUnit(_ name: String, moveTo target: String) {
        guard servingUnits.count > 1, name != target, servingUnits.contains(target) else { return }
        for k in recipes.indices where recipes[k].servingsUnit == name {
            recipes[k].servingsUnit = target
        }
        servingUnits.removeAll { $0 == name }
        save()
    }

    func renameTag(_ old: String, to new: String) {
        let n = new.trimmed
        guard !n.isEmpty else { return }
        for k in recipes.indices where recipes[k].tags.contains(old) {
            var tags = recipes[k].tags.map { $0 == old ? n : $0 }
            var seen = Set<String>()
            tags = tags.filter { seen.insert($0).inserted }
            recipes[k].tags = tags
        }
        save()
    }

    func deleteTag(_ tag: String) {
        for k in recipes.indices {
            recipes[k].tags.removeAll { $0 == tag }
        }
        save()
    }

    // MARK: - Photos

    func photoImage(for recipe: Recipe) -> UIImage? {
        guard let f = recipe.photoFile else { return nil }
        return photoImage(file: f)
    }

    func photoImage(file: String) -> UIImage? {
        if let cached = Self.imageCache.object(forKey: file as NSString) { return cached }
        guard let img = UIImage(contentsOfFile: photosURL.appendingPathComponent(file).path) else { return nil }
        Self.imageCache.setObject(img, forKey: file as NSString)
        return img
    }

    func savePhoto(_ data: Data) -> String? {
        guard let img = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 1600
        let longest = max(img.size.width, img.size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, maxSide / longest)
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            img.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpg = rendered.jpegData(compressionQuality: 0.82) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try jpg.write(to: photosURL.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func removePhotoIfUnused(_ file: String?) {
        guard let file = file else { return }
        if recipes.contains(where: { $0.photoFile == file }) { return }
        try? FileManager.default.removeItem(at: photosURL.appendingPathComponent(file))
        Self.imageCache.removeObject(forKey: file as NSString)
    }

    private func cleanupOrphanPhotos() {
        let used = Set(recipes.compactMap { $0.photoFile })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: photosURL.path)) ?? []
        for f in files where !used.contains(f) {
            try? FileManager.default.removeItem(at: photosURL.appendingPathComponent(f))
            Self.imageCache.removeObject(forKey: f as NSString)
        }
    }

    // MARK: - Sauvegarde / import

    func backupData() throws -> Data {
        var photos: [String: String] = [:]
        for r in recipes {
            if let f = r.photoFile, let d = try? Data(contentsOf: photosURL.appendingPathComponent(f)) {
                photos[f] = d.base64EncodedString()
            }
        }
        let backup = BackupFile(version: 1, exportedAt: Date.nowTruncated, categories: categories, servingUnits: servingUnits, recipes: recipes, photos: photos)
        return try makeEncoder().encode(backup)
    }

    func analyze(data: Data) throws -> ImportAnalysis {
        let backup = try makeDecoder().decode(BackupFile.self, from: data)
        var result = ImportAnalysis(backup: backup)
        for incoming in backup.recipes {
            if let local = recipes.first(where: { $0.id == incoming.id }) {
                if sameContent(local, incoming) {
                    result.identicalCount += 1
                } else {
                    result.conflicts.append(ImportConflict(local: local, incoming: incoming, differences: differences(local, incoming)))
                }
            } else if let local = recipes.first(where: { $0.title.folded == incoming.title.folded }) {
                result.possibleDuplicates.append(PossibleDuplicate(local: local, incoming: incoming))
            } else {
                result.added.append(incoming)
            }
        }
        return result
    }

    private func sameContent(_ a: Recipe, _ b: Recipe) -> Bool {
        differences(a, b).isEmpty
    }

    private func differences(_ a: Recipe, _ b: Recipe) -> [String] {
        var d: [String] = []
        if a.title != b.title { d.append("titre") }
        if a.category != b.category { d.append("catégorie") }
        if a.tags != b.tags { d.append("étiquettes") }
        if a.servings != b.servings || a.servingsUnit != b.servingsUnit { d.append("portions") }
        if a.prepMinutes != b.prepMinutes || a.cookMinutes != b.cookMinutes { d.append("temps") }
        let ia = a.ingredients.map { [$0.quantity, $0.unit, $0.name] }
        let ib = b.ingredients.map { [$0.quantity, $0.unit, $0.name] }
        if ia != ib { d.append("ingrédients") }
        let sa = a.steps.map { "\($0.text)|\($0.timerMinutes ?? -1)" }
        let sb = b.steps.map { "\($0.text)|\($0.timerMinutes ?? -1)" }
        if sa != sb { d.append("étapes") }
        if a.notes != b.notes { d.append("notes") }
        if (a.photoFile == nil) != (b.photoFile == nil) { d.append("photo") }
        return d
    }

    func apply(_ analysis: ImportAnalysis,
               conflictChoices: [UUID: ConflictChoice],
               duplicateChoices: [UUID: DuplicateChoice]) -> String {
        var added = 0
        var updated = 0
        var ignored = analysis.identicalCount

        func importPhoto(_ r: Recipe) {
            guard let f = r.photoFile,
                  let b64 = analysis.backup.photos[f],
                  let data = Data(base64Encoded: b64) else { return }
            try? data.write(to: photosURL.appendingPathComponent(f), options: .atomic)
            Self.imageCache.removeObject(forKey: f as NSString)
        }

        for r in analysis.added {
            importPhoto(r)
            ensureCategory(r.category)
            recipes.append(r)
            added += 1
        }
        for c in analysis.conflicts {
            if conflictChoices[c.id] == .takeFile, let i = recipes.firstIndex(where: { $0.id == c.local.id }) {
                importPhoto(c.incoming)
                ensureCategory(c.incoming.category)
                recipes[i] = c.incoming
                updated += 1
            } else {
                ignored += 1
            }
        }
        for d in analysis.possibleDuplicates {
            switch duplicateChoices[d.id] ?? .ignoreFile {
            case .keepBoth:
                importPhoto(d.incoming)
                ensureCategory(d.incoming.category)
                recipes.append(d.incoming)
                added += 1
            case .replaceWithFile:
                importPhoto(d.incoming)
                ensureCategory(d.incoming.category)
                recipes.removeAll { $0.id == d.local.id }
                recipes.append(d.incoming)
                updated += 1
            case .ignoreFile:
                ignored += 1
            }
        }
        for u in analysis.backup.servingUnits { ensureServingUnit(u) }
        for r in recipes { ensureServingUnit(r.servingsUnit) }
        cleanupOrphanPhotos()
        save()
        return "\(added) recette(s) ajoutée(s), \(updated) mise(s) à jour, \(ignored) ignorée(s)."
    }

    // MARK: - PDF

    func exportPDF(_ list: [Recipe]) -> URL? {
        guard !list.isEmpty else { return nil }
        let data = PDFBuilder.build(recipes: list, categoryOrder: categories, photo: { [self] r in self.photoImage(for: r) })
        var name = list.count == 1 ? list[0].title : "Recueil de recettes"
        for bad in ["/", ":", "\\", "?", "*", "\"", "<", ">", "|"] {
            name = name.replacingOccurrences(of: bad, with: "-")
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
