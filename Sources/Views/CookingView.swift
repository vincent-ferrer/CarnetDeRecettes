import SwiftUI

struct CookingView: View {
    @EnvironmentObject private var store: RecipeStore
    @EnvironmentObject private var timers: TimerManager
    @Environment(\.dismiss) private var dismiss
    let recipeID: UUID
    var initialServings: Int? = nil

    @State private var index = 0
    @State private var servings = 0
    @State private var checked = Set<UUID>()
    @State private var showIngredients = false
    @AppStorage("cookingTextSize") private var textSize = 26.0

    private var recipe: Recipe? {
        store.recipes.first { $0.id == recipeID }
    }

    var body: some View {
        if let r = recipe {
            cooking(r)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func cooking(_ r: Recipe) -> some View {
        VStack(spacing: 12) {
            topBar(r)
            progress(r)
            if r.steps.isEmpty {
                ContentUnavailableView("Aucune étape", systemImage: "list.number")
                    .frame(maxHeight: .infinity)
            } else {
                TabView(selection: $index) {
                    ForEach(Array(r.steps.enumerated()), id: \.element.id) { i, step in
                        stepPage(r, step, i).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            if !timers.timers.isEmpty {
                VStack(spacing: 6) {
                    ForEach(timers.timers) { t in
                        TimerRowView(timer: t)
                    }
                }
            }
            bottomBar(r)
        }
        .padding(.horizontal, 16)
        .screenBackground()
        .sheet(isPresented: $showIngredients) { ingredientsSheet(r) }
        .onAppear {
            if servings == 0 { servings = initialServings ?? r.servings }
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private func topBar(_ r: Recipe) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 40, height: 40)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Fermer le mode cuisine")
            Spacer()
            Text(r.steps.isEmpty ? r.title : "Étape \(index + 1) sur \(r.steps.count)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Menu {
                Button("Texte plus grand") { textSize = min(40, textSize + 2) }
                Button("Texte plus petit") { textSize = max(18, textSize - 2) }
            } label: {
                Image(systemName: "textformat.size").font(.headline).frame(width: 40, height: 40)
            }
            .buttonStyle(.glass)
        }
        .padding(.top, 8)
    }

    private func progress(_ r: Recipe) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<r.steps.count, id: \.self) { i in
                Capsule()
                    .fill(i <= index ? Theme.sage : Theme.muted.opacity(0.3))
                    .frame(height: 4)
            }
        }
    }

    private func stepPage(_ r: Recipe, _ step: RecipeStep, _ i: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("ÉTAPE \(i + 1)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.sageText)
                Text(step.text)
                    .font(Theme.serif(textSize, .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let m = step.timerMinutes {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Minuteur de l’étape").font(.footnote).foregroundStyle(Theme.muted)
                            Text(durationText(m)).font(.title.bold()).foregroundStyle(Theme.clay)
                        }
                        Spacer()
                        Button {
                            timers.start(label: "\(r.title) · étape \(i + 1)", seconds: m * 60)
                        } label: {
                            Text("Lancer").font(.headline).foregroundStyle(Theme.onSage).padding(.horizontal, 12)
                        }
                        .buttonStyle(.glassProminent)
                    }
                    .padding(16)
                    .glassCard()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }

    private func bottomBar(_ r: Recipe) -> some View {
        HStack(spacing: 10) {
            Button {
                withAnimation { index = max(0, index - 1) }
            } label: {
                Text("Précédent").frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.glass)
            .disabled(index == 0)

            Button {
                showIngredients = true
            } label: {
                Image(systemName: "checklist").font(.title3).padding(.vertical, 10)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Ingrédients")

            Button {
                if index >= r.steps.count - 1 {
                    dismiss()
                } else {
                    withAnimation { index += 1 }
                }
            } label: {
                Text(index >= r.steps.count - 1 ? "Terminer" : "Suivant")
                    .font(.headline)
                    .foregroundStyle(Theme.onSage)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.glassProminent)
        }
        .padding(.bottom, 6)
    }

    private func ingredientsSheet(_ r: Recipe) -> some View {
        NavigationStack {
            List {
                Section {
                    Stepper("Pour \(servings) \(ServingUnit.label(r.servingsUnit, count: servings))", value: $servings, in: 1...999)
                }
                Section {
                    ForEach(r.ingredients) { ing in
                        Button {
                            if checked.contains(ing.id) { checked.remove(ing.id) } else { checked.insert(ing.id) }
                        } label: {
                            HStack {
                                Image(systemName: checked.contains(ing.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(Theme.sage)
                                Text(ing.name)
                                    .strikethrough(checked.contains(ing.id))
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                                Text(ing.display(factor: factor(r)))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Ingrédients")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fermer") { showIngredients = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func factor(_ r: Recipe) -> Double {
        r.servings > 0 ? Double(servings) / Double(r.servings) : 1
    }
}

struct TimerRowView: View {
    @EnvironmentObject private var timers: TimerManager
    let timer: RunningTimer

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, Int(timer.end.timeIntervalSince(context.date).rounded(.up)))
            HStack {
                Text(timer.label)
                    .font(.footnote)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer()
                Text(remaining == 0 ? "Terminé" : clock(remaining))
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(remaining == 0 ? Theme.sageText : Theme.clay)
                Button {
                    timers.cancel(timer)
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Arrêter le minuteur")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassCard(18)
        }
    }

    private func clock(_ total: Int) -> String {
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }
}
