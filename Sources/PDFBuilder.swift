import UIKit

enum PDFColors {
    static let text = UIColor(hex: 0x2B2A26)
    static let sage = UIColor(hex: 0x5F7A5A)
    static let sageDark = UIColor(hex: 0x3F5A3B)
    static let muted = UIColor(hex: 0x6B685F)
    static let line = UIColor(hex: 0xCFC8B6)
    static let panel = UIColor(hex: 0xF6F3EC)
}

enum PDFFont {
    static func serif(_ size: CGFloat, _ weight: UIFont.Weight = .regular, italic: Bool = false) -> UIFont {
        var descriptor = UIFont.systemFont(ofSize: size, weight: weight).fontDescriptor
        if let serifDescriptor = descriptor.withDesign(.serif) {
            descriptor = serifDescriptor
        }
        if italic, let italicDescriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.traitItalic)) {
            descriptor = italicDescriptor
        }
        return UIFont(descriptor: descriptor, size: size)
    }
}

struct PDFBlock {
    let height: CGFloat
    let draw: (CGFloat, CGFloat) -> Void
}

enum PDFBuilder {
    /// Une seule recette : un PDF avec uniquement cette recette.
    /// Plusieurs recettes : un recueil (couverture, sommaire, recettes, index).
    static func build(recipes: [Recipe], categoryOrder: [String], photo: @escaping (Recipe) -> UIImage?) -> Data {
        if recipes.count == 1 {
            let composer = PDFComposer(showFooter: false, photo: photo)
            return composer.render { composer.drawRecipe(recipes[0]) }
        }
        let ordered = order(recipes, categoryOrder: categoryOrder)
        // Première passe : on relève les numéros de page de chaque recette.
        let first = PDFComposer(showFooter: true, photo: photo)
        _ = first.render { first.drawBook(ordered, categoryOrder: categoryOrder, pages: [:]) }
        // Seconde passe : mêmes pages, avec les vrais numéros dans le sommaire et l'index.
        let second = PDFComposer(showFooter: true, photo: photo)
        return second.render { second.drawBook(ordered, categoryOrder: categoryOrder, pages: first.startPages) }
    }

    static func order(_ recipes: [Recipe], categoryOrder: [String]) -> [Recipe] {
        func rank(_ r: Recipe) -> Int {
            categoryOrder.firstIndex(of: r.category) ?? Int.max
        }
        return recipes.sorted { a, b in
            let ra = rank(a)
            let rb = rank(b)
            if ra != rb { return ra < rb }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }
}

final class PDFComposer {
    let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    let margin: CGFloat = 48
    let showFooter: Bool
    let photo: (Recipe) -> UIImage?
    var ctx: UIGraphicsPDFRendererContext?
    var y: CGFloat = 0
    var pageNumber = 0
    var startPages: [UUID: Int] = [:]

    var contentWidth: CGFloat { pageRect.width - 2 * margin }
    var bottom: CGFloat { pageRect.height - 64 }

    init(showFooter: Bool, photo: @escaping (Recipe) -> UIImage?) {
        self.showFooter = showFooter
        self.photo = photo
    }

    func render(_ body: () -> Void) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: "Carnet de recettes"]
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        return renderer.pdfData { context in
            self.ctx = context
            self.pageNumber = 0
            self.startPages = [:]
            body()
        }
    }

    // MARK: - Pages et texte

    func newPage() {
        ctx?.beginPage()
        pageNumber += 1
        UIColor.white.setFill()
        UIRectFill(pageRect)
        y = margin
        if showFooter && pageNumber > 1 { drawFooter() }
    }

    func ensureSpace(_ h: CGFloat) {
        if y + h > bottom { newPage() }
    }

    func drawFooter() {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9),
            .foregroundColor: PDFColors.muted
        ]
        let left = "Carnet de recettes" as NSString
        left.draw(at: CGPoint(x: margin, y: pageRect.height - 38), withAttributes: attrs)
        let number = "\(pageNumber)" as NSString
        let w = number.size(withAttributes: attrs).width
        number.draw(at: CGPoint(x: pageRect.width - margin - w, y: pageRect.height - 38), withAttributes: attrs)
    }

    func attr(_ text: String,
              font: UIFont,
              color: UIColor = PDFColors.text,
              align: NSTextAlignment = .left,
              kern: CGFloat = 0,
              lineSpacing: CGFloat = 2,
              truncate: Bool = false) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineSpacing = lineSpacing
        style.lineBreakMode = truncate ? .byTruncatingTail : .byWordWrapping
        return NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
            .kern: kern
        ])
    }

    func height(_ a: NSAttributedString, width: CGFloat) -> CGFloat {
        let rect = a.boundingRect(with: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude),
                                  options: [.usesLineFragmentOrigin, .usesFontLeading],
                                  context: nil)
        return ceil(rect.height)
    }

    @discardableResult
    func drawText(_ a: NSAttributedString, x: CGFloat, y: CGFloat, width: CGFloat, fixedHeight: CGFloat? = nil) -> CGFloat {
        let h = fixedHeight ?? height(a, width: width)
        a.draw(with: CGRect(x: x, y: y, width: width, height: h + 2),
               options: [.usesLineFragmentOrigin, .usesFontLeading],
               context: nil)
        return h
    }

    func hairline(at yPos: CGFloat) {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: margin, y: yPos))
        p.addLine(to: CGPoint(x: margin + contentWidth, y: yPos))
        p.lineWidth = 0.6
        PDFColors.line.setStroke()
        p.stroke()
    }

    func dotted(from x1: CGFloat, to x2: CGFloat, at yPos: CGFloat) {
        guard x2 > x1 else { return }
        let p = UIBezierPath()
        p.move(to: CGPoint(x: x1, y: yPos))
        p.addLine(to: CGPoint(x: x2, y: yPos))
        p.lineWidth = 0.8
        p.setLineDash([1, 3], count: 2, phase: 0)
        PDFColors.line.setStroke()
        p.stroke()
    }

    // MARK: - Une recette

    func drawRecipe(_ r: Recipe) {
        newPage()
        startPages[r.id] = pageNumber
        let w = contentWidth
        let image = photo(r)

        let category = (r.category.isEmpty ? "Sans catégorie" : r.category).uppercased()
        y += drawText(attr(category, font: PDFFont.serif(10, .medium), color: PDFColors.sageDark, align: .center, kern: 3),
                      x: margin, y: y, width: w) + 6
        y += drawText(attr(r.title, font: PDFFont.serif(image == nil ? 38 : 34, .semibold), align: .center, lineSpacing: 0),
                      x: margin, y: y, width: w) + 10

        let rule = UIBezierPath()
        rule.move(to: CGPoint(x: pageRect.midX - 32, y: y))
        rule.addLine(to: CGPoint(x: pageRect.midX + 32, y: y))
        rule.lineWidth = 1
        PDFColors.sage.setStroke()
        rule.stroke()
        y += 16

        if let img = image, let cg = ctx?.cgContext {
            let h: CGFloat = 160
            let rect = CGRect(x: margin, y: y, width: w, height: h)
            cg.saveGState()
            UIBezierPath(roundedRect: rect, cornerRadius: 6).addClip()
            let scale = max(w / img.size.width, h / img.size.height)
            let dw = img.size.width * scale
            let dh = img.size.height * scale
            img.draw(in: CGRect(x: rect.midX - dw / 2, y: rect.midY - dh / 2, width: dw, height: dh))
            cg.restoreGState()
            y += h + 14
        }

        // Personnes et temps
        let cols: [(String, String)] = [
            ("\(r.servings)", "personnes"),
            (durationText(r.prepMinutes), "préparation"),
            (durationText(r.cookMinutes), "cuisson")
        ]
        let colW = w / 3
        let top = y
        hairline(at: top)
        for (i, c) in cols.enumerated() {
            let x = margin + CGFloat(i) * colW
            drawText(attr(c.0, font: PDFFont.serif(15, .semibold), align: .center), x: x, y: top + 8, width: colW)
            drawText(attr(c.1, font: UIFont.systemFont(ofSize: 10), color: PDFColors.muted, align: .center), x: x, y: top + 28, width: colW)
        }
        y = top + 50
        hairline(at: y)
        y += 12

        if !r.tags.isEmpty {
            let t = attr(r.tags.joined(separator: "  ·  "), font: PDFFont.serif(10, .regular, italic: true), color: PDFColors.muted, align: .center)
            y += drawText(t, x: margin, y: y, width: w) + 10
        }
        y += 6

        // Deux colonnes : ingrédients à gauche, préparation à droite
        let leftW: CGFloat = 190
        let gap: CGFloat = 28
        let rightW = w - leftW - gap
        var left: [PDFBlock] = [headingBlock("Ingrédients")]
        for ing in r.ingredients {
            left.append(ingredientBlock(ing, width: leftW))
        }
        var right: [PDFBlock] = [headingBlock("Préparation")]
        for (i, s) in r.steps.enumerated() {
            right.append(stepBlock(i + 1, s, width: rightW))
        }
        flowColumns(left: left, right: right, leftX: margin, rightX: margin + leftW + gap, continuedTitle: r.title)

        if !r.notes.trimmed.isEmpty {
            drawNotes(r.notes)
        }
    }

    func headingBlock(_ title: String) -> PDFBlock {
        let a = attr(title, font: PDFFont.serif(14, .semibold), color: PDFColors.sageDark, kern: 0.3)
        return PDFBlock(height: 26) { x, yy in
            self.drawText(a, x: x, y: yy, width: 220)
        }
    }

    func ingredientBlock(_ ing: Ingredient, width: CGFloat) -> PDFBlock {
        let qtyW: CGFloat = 70
        let nameW = width - qtyW - 6
        let nameAttr = attr(ing.name, font: PDFFont.serif(12), lineSpacing: 1)
        let qtyAttr = attr(ing.display(), font: PDFFont.serif(12), color: PDFColors.muted, align: .right, lineSpacing: 1)
        let h = max(height(nameAttr, width: nameW), height(qtyAttr, width: qtyW)) + 10
        return PDFBlock(height: h) { x, yy in
            self.drawText(nameAttr, x: x, y: yy + 5, width: nameW)
            self.drawText(qtyAttr, x: x + width - qtyW, y: yy + 5, width: qtyW)
            self.dotted(from: x, to: x + width, at: yy + h - 1)
        }
    }

    func stepBlock(_ number: Int, _ step: RecipeStep, width: CGFloat) -> PDFBlock {
        let textW = width - 30
        let text = NSMutableAttributedString(attributedString: attr(step.text, font: PDFFont.serif(12), lineSpacing: 3))
        if let m = step.timerMinutes {
            text.append(attr("   ·  minuteur " + durationText(m), font: PDFFont.serif(10, .regular, italic: true), color: PDFColors.muted))
        }
        let numberAttr = attr("\(number)", font: UIFont.systemFont(ofSize: 10, weight: .semibold), color: PDFColors.sageDark, align: .center)
        let h = max(22, height(text, width: textW)) + 10
        return PDFBlock(height: h) { x, yy in
            let circle = UIBezierPath(ovalIn: CGRect(x: x, y: yy + 1, width: 20, height: 20))
            circle.lineWidth = 0.8
            PDFColors.sage.setStroke()
            circle.stroke()
            self.drawText(numberAttr, x: x, y: yy + 5, width: 20)
            self.drawText(text, x: x + 30, y: yy + 2, width: textW)
        }
    }

    func flowColumns(left: [PDFBlock], right: [PDFBlock], leftX: CGFloat, rightX: CGFloat, continuedTitle: String) {
        var li = 0
        var ri = 0
        var startY = y
        var firstPass = true
        while li < left.count || ri < right.count {
            var ly = startY
            var ry = startY
            while li < left.count, (ly + left[li].height <= bottom || (!firstPass && ly == startY)) {
                left[li].draw(leftX, ly)
                ly += left[li].height
                li += 1
            }
            while ri < right.count, (ry + right[ri].height <= bottom || (!firstPass && ry == startY)) {
                right[ri].draw(rightX, ry)
                ry += right[ri].height
                ri += 1
            }
            y = max(ly, ry)
            if li < left.count || ri < right.count {
                newPage()
                let t = attr("\(continuedTitle) (suite)", font: PDFFont.serif(10, .regular, italic: true), color: PDFColors.muted, align: .center)
                y += drawText(t, x: margin, y: y, width: contentWidth) + 14
                startY = y
                firstPass = false
            }
        }
    }

    func drawNotes(_ notes: String) {
        let textW = contentWidth - 32
        let text = NSMutableAttributedString()
        text.append(attr("Notes — ", font: PDFFont.serif(11.5, .semibold, italic: true), color: PDFColors.sageDark, lineSpacing: 3))
        text.append(attr(notes.trimmed, font: PDFFont.serif(11.5, .regular, italic: true), lineSpacing: 3))
        let h = height(text, width: textW) + 24
        y += 10
        if y + h > bottom { newPage() }
        let box = CGRect(x: margin, y: y, width: contentWidth, height: h)
        PDFColors.panel.setFill()
        UIRectFill(box)
        PDFColors.sage.setFill()
        UIRectFill(CGRect(x: margin, y: y, width: 3, height: h))
        drawText(text, x: margin + 16, y: y + 12, width: textW)
        y += h
    }

    // MARK: - Recueil

    func drawBook(_ ordered: [Recipe], categoryOrder: [String], pages: [UUID: Int]) {
        drawCover(count: ordered.count)
        drawTOC(ordered, categoryOrder: categoryOrder, pages: pages)
        for r in ordered {
            drawRecipe(r)
        }
        drawIndex(ordered, pages: pages)
    }

    func drawCover(count: Int) {
        newPage()
        y = 270
        y += drawText(attr("Mon carnet de recettes", font: PDFFont.serif(40, .semibold), align: .center, lineSpacing: 2),
                      x: margin, y: y, width: contentWidth) + 18
        let rule = UIBezierPath()
        rule.move(to: CGPoint(x: pageRect.midX - 32, y: y))
        rule.addLine(to: CGPoint(x: pageRect.midX + 32, y: y))
        rule.lineWidth = 1
        PDFColors.sage.setStroke()
        rule.stroke()
        y += 20
        let n = count > 1 ? "\(count) recettes" : "\(count) recette"
        y += drawText(attr(n, font: PDFFont.serif(14), color: PDFColors.muted, align: .center), x: margin, y: y, width: contentWidth) + 6
        let date = Date().formatted(.dateTime.day().month(.wide).year())
        drawText(attr(date, font: PDFFont.serif(12, .regular, italic: true), color: PDFColors.muted, align: .center), x: margin, y: y, width: contentWidth)
    }

    func entryLine(title: String, page: Int?, indent: CGFloat = 0) {
        ensureSpace(22)
        let font = PDFFont.serif(12)
        let pageWidth: CGFloat = 34
        let avail = contentWidth - indent - pageWidth - 8
        let titleAttr = attr(title, font: font, truncate: true)
        let titleWidth = min(titleAttr.size().width, avail)
        drawText(titleAttr, x: margin + indent, y: y, width: avail, fixedHeight: font.lineHeight)
        let pageText = page.map { String($0) } ?? "–"
        drawText(attr(pageText, font: font, color: PDFColors.muted, align: .right),
                 x: margin + contentWidth - pageWidth, y: y, width: pageWidth, fixedHeight: font.lineHeight)
        dotted(from: margin + indent + titleWidth + 6, to: margin + contentWidth - pageWidth - 4, at: y + font.lineHeight - 3)
        y += 21
    }

    func sectionLabel(_ text: String) {
        ensureSpace(40)
        y += drawText(attr(text.uppercased(), font: PDFFont.serif(10.5, .semibold), color: PDFColors.sageDark, kern: 2.5),
                      x: margin, y: y, width: contentWidth) + 8
    }

    func drawTOC(_ ordered: [Recipe], categoryOrder: [String], pages: [UUID: Int]) {
        newPage()
        y += drawText(attr("Sommaire", font: PDFFont.serif(28, .semibold)), x: margin, y: y, width: contentWidth) + 18
        var names = categoryOrder
        for r in ordered where !names.contains(r.category) {
            names.append(r.category)
        }
        for name in names {
            let items = ordered.filter { $0.category == name }
            if items.isEmpty { continue }
            sectionLabel(name.isEmpty ? "Sans catégorie" : name)
            for r in items {
                entryLine(title: r.title, page: pages[r.id])
            }
            y += 10
        }
    }

    func drawIndex(_ ordered: [Recipe], pages: [UUID: Int]) {
        newPage()
        y += drawText(attr("Index", font: PDFFont.serif(28, .semibold)), x: margin, y: y, width: contentWidth) + 18
        sectionLabel("Toutes les recettes (A–Z)")
        let alpha = ordered.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        for r in alpha {
            entryLine(title: r.title, page: pages[r.id])
        }
        let tags = Set(ordered.flatMap { $0.tags }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        if !tags.isEmpty {
            y += 16
            sectionLabel("Par étiquette")
            for tag in tags {
                let items = alpha.filter { $0.tags.contains(tag) }
                ensureSpace(48)
                y += drawText(attr(tag, font: PDFFont.serif(12, .semibold, italic: true), color: PDFColors.sageDark),
                              x: margin, y: y, width: contentWidth) + 6
                for r in items {
                    entryLine(title: r.title, page: pages[r.id], indent: 14)
                }
                y += 6
            }
        }
    }
}
