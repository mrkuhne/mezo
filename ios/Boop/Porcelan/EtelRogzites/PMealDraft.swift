import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// **The confirmation card** („Ezt látom", „Nézd át", „Javítás"): what Atlas read, to look over and save with one tap.
/// The head is the plate (`PMealPlateHero`): his photo across the sheet with the meal's name and total on it. Under it when
/// he ate (folded), Atlas's notes, the lines on one tray (each: where it came from as an icon, the name he can change,
/// the amount between − and +, its four values, the marks that matter to him, a round way off the plate), then the
/// ways to add one more thing. The foot: the round discard on the left, the filled save on the right.
struct PMealDraftPage: View {
    @Bindable var model: MealComposerModel
    let cardPhoto: UIImage?
    var typing: FocusState<Bool>.Binding
    let savingProblem: String?
    let onSwap: (Int) -> Void
    let onPhoto: () -> Void
    let onBarcode: () -> Void
    let onSave: () -> Void
    let onDiscard: () -> Void

    /// What the step is; only spoken, the plate is the heading (owner, 2026-12-22: „az ezt látom rész nem kell").
    private var title: String { model.isEditing ? "Javítás" : model.adopted ? "Nézd át" : "Ezt látom" }
    private var photo: UIImage? { model.photo.flatMap(UIImage.init(data:)) ?? cardPhoto }

    var body: some View {
        PMealStepPage(title: title, closable: !model.saving, hero: model.draft.map { AnyView(PMealPlateHero(step: title, draft: $0, photo: photo, figureShown: !typing.wrappedValue)) }) {
            if let draft = model.draft {
                PMealWhenRow(model: model)
                if model.redated {
                    PCSheetNote("Ez a rögzítés több mint egy hete készült, a szerver már nem fogadja el a régi napra — a mai napra kerül.")
                }
                if let text = model.usualNote { PCSheetNote(text) }
                // an empty plate is said once, by the well under it; a barcode's own reason is said here
                if let notice = draftNotice(draft), !draft.items.isEmpty || draft.barcode != nil || draft.lookupFailed { PCSheetNote(notice) }
                lines(draft)
                if draftHasUnknownAllergens(draft, profile: model.profile) {
                    PCSheetNote("Egyes tételeknél nincs allergén-adat, ezért ott nem jelzek semmit — ez nem azt jelenti, hogy nincs benne.")
                }
                if let note = draft.note, !note.isEmpty { PCAtlasNote(text: note) }
                more
            }
        } foot: {
            VStack(spacing: 8) {
            if let savingProblem { PMealProblem(text: savingProblem) }
            HStack(alignment: .bottom, spacing: 12) {
                if !model.isEditing {
                    PCRoundButton("trash", label: model.adopted ? "Elvetem" : "Mégsem, elvetem a vázlatot", size: 48, action: onDiscard)
                        .padding(.bottom, 4)
                }
                PCSheetFoot(model.saving ? "Mentem…" : "Mentem", busy: model.saving, disabled: !model.canSave, action: onSave)
            }
            }
        }
    }

    // MARK: The lines

    @ViewBuilder private func lines(_ draft: MealDraft) -> some View {
        if draft.items.isEmpty {
            PCWell {
                Text("Nem ismertem fel semmit. Tegyél hozzá lent egy receptet, egy kamra-tételt, vagy írd le másképp.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    PCGroupHead("A tányéron")
                    Text("\(draft.items.count) tétel").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                ForEach(Array(draft.items.enumerated()), id: \.offset) { i, item in
                    PMealDraftLine(model: model, index: i, item: item, onSwap: { onSwap(i) })
                        .background { PCRaised(radius: PC.tileRadius) }
                }
            }
        }
    }

    // MARK: One more thing onto the same plate

    private var more: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Hozzáteszek")
            PMealDoorRow(doors: (model.isEditing ? [] : [PMealDoor(symbol: PMealDoorRow.photo, title: "Fotó", action: onPhoto)]) + [
                PMealDoor(symbol: PMealDoorRow.recipe, title: "Recept") { model.addMore(.recipes) },
                PMealDoor(symbol: PMealDoorRow.pantry, title: "Kamra") { model.addMore(.pantry) },
                PMealDoor(symbol: PMealDoorRow.barcode, title: "Vonalkód", action: onBarcode),
            ])
            let empty = model.moreText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            HStack(alignment: .center, spacing: 10) {
                PCWell(padding: 0) {
                    TextField("", text: $model.moreText, prompt: Text("…vagy írd le, mi volt még").foregroundStyle(PC.ink3), axis: .vertical)
                        .lineLimit(1...3).font(PCFont.body).foregroundStyle(PC.ink).focused(typing)
                        .padding(.horizontal, 16).padding(.vertical, 13)
                        .accessibilityLabel("Mi volt még")
                }
                PCRoundButton("plus", label: "Hozzáadom a leírtakat", filled: !empty, size: 46) {
                    typing.wrappedValue = false; Task { await model.addFromBoop(photo: nil) }
                }
                .disabled(empty).opacity(empty ? 0.45 : 1)
            }
            if let p = model.problem { PMealProblem(text: p) }
        }
    }
}

/// **The plate as the page's head** (owner, 2026-12-22: „kaja és a képe legyen legfelül … full screen width és a kártyák
/// rajta"): his photo edge to edge from the top of the sheet, the meal's name and the four total tiles on it over a
/// shade. Without a photo the same head in honey with the eating figure. At the accessibility sizes the words stand
/// under the picture, on the page.
struct PMealPlateHero: View {
    let step: String
    let draft: MealDraft
    let photo: UIImage?
    var figureShown = true
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    private var big: Bool { typeSize.isAccessibilitySize }
    private var figure: Bool { figureShown && PCFigure.shows("etkezik", sex: sex, typeSize: typeSize) }

    var body: some View {
        if let photo {
            if big {
                VStack(spacing: 0) {
                    picture(photo).frame(height: 240).clipped()
                    words(PC.ink).padding(.horizontal, PC.margin).padding(.top, 18)
                }
            } else {
                // the shade belongs to the words: however long the name, its first line stands on the full shade
                words(.white)
                    .padding(.horizontal, PC.margin).padding(.top, 90).padding(.bottom, 16)
                    .background {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).frame(height: 90)
                            LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                        }
                    }
                    .padding(.top, 120)
                    .background { picture(photo) }
                    .clipped()
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if figure {
                    PCHeadFigure("etkezik", height: 130, maxWidth: 150, melts: true)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 44)
                        .padding(.bottom, -34)
                }
                words(PC.ink)
            }
            .padding(.horizontal, PC.margin).padding(.top, figure ? 22 : 76).padding(.bottom, 18)
            .background { PCHue.food.tint }
        }
    }

    private func picture(_ photo: UIImage) -> some View {
        Color.clear.overlay { Image(uiImage: photo).resizable().scaledToFill() }.clipped().accessibilityHidden(true)
    }

    private func words(_ ink: Color) -> some View {
        let t = draft.total
        return VStack(alignment: .leading, spacing: 12) {
            Text(draftTitle(draft)).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("\(step): \(draftTitle(draft))")
                .accessibilityAddTraits(.isHeader)
            PMealMacroTiles(kcal: t.kcal, p: t.p, c: t.c, f: t.f, big: true)
                .accessibilityLabel("Összesen: " + PMealMacroTiles.spoken(kcal: t.kcal, p: t.p, c: t.c, f: t.f))
        }
    }
}

/// **One line of the plate.** Where it came from is its icon (a recipe's book, the pantry's jar, Atlas's spark for an
/// estimate); the name is typed over in place; „Melyik volt?" opens the other items of his when Atlas is unsure; a
/// line to look over carries a honey „Nézd át". Then the amount (grams and millilitres by ten, servings and pieces by
/// a half, the number typeable) and its four values; the marks that matter to him close it.
struct PMealDraftLine: View {
    @Bindable var model: MealComposerModel
    let index: Int
    let item: DraftItem
    let onSwap: () -> Void
    @FocusState private var naming: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The name wraps, so Return would type a line break into it: Return keeps the name as it was, a pasted break
    /// becomes a space.
    static func typedName(_ new: String, was old: String) -> String {
        guard new.contains(where: \.isNewline) else { return new }
        let without = new.filter { !$0.isNewline }
        return without == old ? old : new.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    private var symbol: String {
        switch item.source {
        case .recipe: PMealDoorRow.recipe
        case .pantry: item.recipeId != nil ? PMealDoorRow.recipe : PMealDoorRow.pantry
        case .estimate: "sparkle"
        }
    }
    private var doubt: Bool { draftSourceTag(item).contains("nézd át") }
    private var step: Double { ["g", "ml"].contains(item.unit.lowercased()) ? 10 : 0.5 }

    /// What the source pill said today, now only spoken: „becslés", „kamra", „<recept> része", the usual amount.
    private var sourceSpoken: String {
        var parts = [draftSourceTag(item)]
        if item.amountBasis == "USUAL" { parts.append("nálad szokásos \(huNumber(item.amount)) \(item.unit)") }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        let badges = draftBadges(for: item, profile: model.profile)
        let c = item.contribution
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                PCGlyphSeat(symbol, hue: item.source == .estimate ? .neutral : .food, size: 46)
                    .accessibilityLabel(sourceSpoken)
                VStack(alignment: .leading, spacing: 6) {
                    TextField("", text: Binding(get: { item.name }, set: { new in
                        if new.contains(where: \.isNewline) { naming = false }
                        model.rename(index, Self.typedName(new, was: item.name))
                    }), axis: .vertical)
                        .focused($naming).submitLabel(.done)
                        .font(PCFont.tile).foregroundStyle(PC.ink)
                        .accessibilityLabel("Tétel neve")
                        .accessibilityHint(sourceSpoken)
                    if item.isUnsure {
                        Button(action: onSwap) {
                            HStack(spacing: 5) {
                                Text("Melyik volt?")
                                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).accessibilityHidden(true)
                            }
                            .font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(PCHue.food.text)
                            .padding(.horizontal, 12).frame(minHeight: 30)
                            .background { PCRaised(radius: 15, tint: .food) }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress())
                        .accessibilityLabel("Nem vagyok biztos benne, melyik volt")
                        .accessibilityHint("Koppints, és válaszd ki, melyik volt")
                    } else if doubt {
                        PCStatusPill("Nézd át", hue: .food)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PCRoundButton("xmark", label: "\(item.name) levétele a tányérról", size: 34) { model.remove(index) }
            }
            PMealMacroTiles(kcal: c.kcal, p: c.p, c: c.c, f: c.f)
            amountControl
            if !badges.isEmpty { NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(badges) { PMealBadge(badge: $0) } } }
        }
        .padding(14)
    }

    /// − amount + in one pressed-in capsule across the card; the number is typeable.
    private var amountControl: some View {
        HStack(spacing: 0) {
            stepButton("minus", "\(item.name) kevesebb") { model.setAmount(index, max(0, item.amount - step)) }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                TextField("", value: Binding(get: { item.amount }, set: { model.setAmount(index, $0) }), format: .number)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    .font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                    .frame(minWidth: 44, maxWidth: big ? .infinity : 72)
                    .accessibilityLabel("\(item.name) mennyisége")
                Text(item.unit).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1).fixedSize()
            }
            .padding(.horizontal, 4)
            Spacer(minLength: 0)
            stepButton("plus", "\(item.name) több") { model.setAmount(index, item.amount + step) }
        }
        .padding(3)
        .background { PCPressed(radius: 24) }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var big: Bool { typeSize.isAccessibilitySize }

    private func stepButton(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(PC.ink)
                .frame(width: 38, height: 38).background { PCRaised(radius: 19) }
                .frame(width: 44, height: 44).contentShape(Circle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(label)
    }
}

/// **„Melyik volt?"** (mezo-r36n9.303): the unsure line's other items of his, most likely first. Atlas's guess is
/// pressed in with a tick; a tap on another one swaps it. His pick is remembered on save.
struct PMealSwapSheet: View {
    let item: DraftItem
    let onPick: (DraftAlternative) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage("Melyik volt?", onClose: { dismiss() }) {
            if let said = item.saidName {
                Text("„\(said)”").font(PCFont.display(20, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Amit mondtál: \(said)")
            }
            PCTray {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.onAction)
                        .frame(width: 26, height: 26).background(Circle().fill(PC.action)).accessibilityHidden(true)
                    Text(item.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    PCSymbol("sparkle", size: 16).foregroundStyle(PCHue.food.strong).accessibilityHidden(true)
                }
                .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 56)
                .background { PCPressed(radius: PC.tileRadius) }
                .padding(6)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.name), Atlas tippje")
                ForEach(item.alternatives ?? [], id: \.name) { alt in
                    PCRule(inset: 56)
                    Button { onPick(alt) } label: {
                        HStack(spacing: 12) {
                            Circle().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 1.5).frame(width: 26, height: 26)
                                .accessibilityHidden(true)
                            Text(alt.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            Text("\(huNumber(alt.amount)) \(alt.unit)").font(PCFont.footnote).foregroundStyle(PC.ink2)
                            if alt.timesLogged > 0 {
                                Text("\(alt.timesLogged)×").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink3)
                            }
                        }
                        .padding(.horizontal, 22).padding(.vertical, 12).frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityLabel("\(alt.name), \(huNumber(alt.amount)) \(alt.unit), \(Self.timesLine(alt.timesLogged))")
                    .accessibilityHint("Koppints, ha ez volt")
                }
            }
            PCSheetNote("Amit választasz, megjegyzem — legközelebb ezzel kezdek.")
        }
    }

    static func timesLine(_ n: Int) -> String { n > 0 ? "az elmúlt hónapokban \(n)× naplóztad" : "még nem naplóztad" }
}
