import Foundation

struct Ingredient: Codable, Identifiable, Hashable {
    var id = UUID()
    var quantity: String = ""
    var unit: String = ""
    var name: String = ""
}

struct RecipeStep: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String = ""
    var timerMinutes: Int? = nil
}

struct Recipe: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String = ""
    var category: String = ""
    var tags: [String] = []
    var servings: Int = 4
    var servingsUnit: String = "personne"
    var prepMinutes: Int = 0
    var cookMinutes: Int = 0
    var ingredients: [Ingredient] = []
    var steps: [RecipeStep] = []
    var notes: String = ""
    var isFavorite: Bool = false
    var photoFile: String? = nil
    var modifiedAt: Date = Date.nowTruncated

    enum CodingKeys: String, CodingKey {
        case id, title, category, tags, servings, servingsUnit, prepMinutes, cookMinutes
        case ingredients, steps, notes, isFavorite, photoFile, modifiedAt
    }
}

// Lecture tolérante : les anciennes données (sans unité de portions) restent lisibles.
extension Recipe {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        servings = try c.decodeIfPresent(Int.self, forKey: .servings) ?? 4
        servingsUnit = try c.decodeIfPresent(String.self, forKey: .servingsUnit) ?? "personne"
        prepMinutes = try c.decodeIfPresent(Int.self, forKey: .prepMinutes) ?? 0
        cookMinutes = try c.decodeIfPresent(Int.self, forKey: .cookMinutes) ?? 0
        ingredients = try c.decodeIfPresent([Ingredient].self, forKey: .ingredients) ?? []
        steps = try c.decodeIfPresent([RecipeStep].self, forKey: .steps) ?? []
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        photoFile = try c.decodeIfPresent(String.self, forKey: .photoFile)
        modifiedAt = try c.decodeIfPresent(Date.self, forKey: .modifiedAt) ?? Date.nowTruncated
    }
}

struct BackupFile: Codable {
    var version: Int = 1
    var exportedAt: Date = Date.nowTruncated
    var categories: [String] = []
    var servingUnits: [String] = []
    var recipes: [Recipe] = []
    var photos: [String: String] = [:]

    enum CodingKeys: String, CodingKey {
        case version, exportedAt, categories, servingUnits, recipes, photos
    }
}

extension BackupFile {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        exportedAt = try c.decodeIfPresent(Date.self, forKey: .exportedAt) ?? Date.nowTruncated
        categories = try c.decodeIfPresent([String].self, forKey: .categories) ?? []
        servingUnits = try c.decodeIfPresent([String].self, forKey: .servingUnits) ?? []
        recipes = try c.decodeIfPresent([Recipe].self, forKey: .recipes) ?? []
        photos = try c.decodeIfPresent([String: String].self, forKey: .photos) ?? [:]
    }
}

/// Unités de portions (« personne », « part », « biscuit »…), au singulier.
enum ServingUnit {
    static let defaults = ["personne", "part", "biscuit"]

    static func label(_ unit: String, count: Int) -> String {
        let u = unit.trimmed.isEmpty ? "personne" : unit.trimmed
        if count > 1, let last = u.last, !"sxz".contains(last) { return u + "s" }
        return u
    }
}

extension Date {
    static var nowTruncated: Date {
        Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var folded: String { trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
}

func durationText(_ minutes: Int) -> String {
    if minutes <= 0 { return "—" }
    let h = minutes / 60
    let m = minutes % 60
    if h == 0 { return "\(m) min" }
    if m == 0 { return "\(h) h" }
    return "\(h) h \(m)"
}

enum Quantity {
    static func parse(_ s: String) -> Double? {
        let t = s.trimmed.replacingOccurrences(of: ",", with: ".")
        if t.isEmpty { return nil }
        if let v = Double(t), v.isFinite { return v }
        let parts = t.split(separator: "/")
        if parts.count == 2,
           let a = Double(parts[0].trimmingCharacters(in: .whitespaces)),
           let b = Double(parts[1].trimmingCharacters(in: .whitespaces)),
           b != 0 {
            return a / b
        }
        return nil
    }

    static func scaled(_ s: String, factor: Double) -> String {
        if abs(factor - 1) < 0.0001 { return s }
        guard let v = parse(s) else { return s }
        return format(v * factor)
    }

    static func format(_ v: Double) -> String {
        if v >= 10 { return String(Int(v.rounded())) }
        let whole = Int(v.rounded(.down))
        let frac = v - Double(whole)
        let table: [(Double, String)] = [(0, ""), (0.25, "¼"), (1.0 / 3.0, "⅓"), (0.5, "½"), (2.0 / 3.0, "⅔"), (0.75, "¾"), (1, "")]
        var best = table[0]
        for item in table where abs(frac - item.0) < abs(frac - best.0) {
            best = item
        }
        if abs(frac - best.0) < 0.05 {
            let w = best.0 == 1 ? whole + 1 : whole
            if best.1.isEmpty { return w == 0 ? decimal(v) : String(w) }
            return w == 0 ? best.1 : "\(w) \(best.1)"
        }
        return decimal(v)
    }

    private static func decimal(_ v: Double) -> String {
        String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}

extension Ingredient {
    func display(factor: Double = 1) -> String {
        let q = Quantity.scaled(quantity, factor: factor)
        return [q, unit].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

extension Recipe {
    var idString: String { id.uuidString.replacingOccurrences(of: "-", with: "").lowercased() }
    var shortID: String { String(idString.prefix(8)) }
    var servingsText: String { "\(servings) \(ServingUnit.label(servingsUnit, count: servings))" }

    var metaLine: String {
        var parts = [category.isEmpty ? "Sans catégorie" : category, servingsText]
        let total = prepMinutes + cookMinutes
        if total > 0 { parts.append(durationText(total)) }
        return parts.joined(separator: " · ")
    }

    func matches(query: String) -> Bool {
        let q = query.trimmed
        if q.isEmpty { return true }
        let separators: Set<Character> = ["+", ",", ";"]
        let rawTokens: [String]
        if q.contains(where: { separators.contains($0) }) {
            rawTokens = q.split(whereSeparator: { separators.contains($0) }).map { String($0) }
        } else {
            rawTokens = q.split(whereSeparator: { $0 == " " }).map { String($0) }
        }
        let tokens = rawTokens.map { $0.folded }.filter { !$0.isEmpty }
        if tokens.isEmpty { return true }
        var haystack = [title, category] + tags
        haystack += ingredients.map { $0.name }
        let folded = haystack.map { $0.folded }
        return tokens.allSatisfy { token in
            if folded.contains(where: { $0.contains(token) }) { return true }
            let idToken = token.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
            return idToken.count >= 4 && idString.hasPrefix(idToken)
        }
    }
}
