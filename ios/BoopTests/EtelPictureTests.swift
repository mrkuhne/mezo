import BoopCore
import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
import UIKit
@testable import Boop

/// The day, the recipe list and the picture bytes; counts what was asked, and can do something while a picture is loading.
private final class PictureTransport: ClientTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var json: [String: String] = [:]
    private var pictures: [String: (data: Data?, offline: Bool)] = [:]
    private var during: (@Sendable () async -> Void)?
    private var duringList: (@Sendable () async -> Void)?
    private var asked: [(op: String, path: String)] = []

    func on(_ op: String, _ body: String?) { lock.withLock { json[op] = body } }
    /// nil = the server has no picture there (404).
    func picture(_ id: UUID, _ data: Data?, offline: Bool = false) { lock.withLock { pictures[id.uuidString.lowercased()] = (data, offline) } }
    func onceDuringAPicture(_ work: @escaping @Sendable () async -> Void) { lock.withLock { during = work } }
    func onceDuringTheList(_ work: @escaping @Sendable () async -> Void) { lock.withLock { duringList = work } }
    func count(_ op: String) -> Int { lock.withLock { asked.filter { $0.op == op }.count } }
    var ops: [String] { lock.withLock { asked.map(\.op) } }

    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        let path = request.path ?? ""
        if operationID == "getMealPhoto" || operationID == "getRecipeImage" {
            let (answer, work) = lock.withLock { () -> ((data: Data?, offline: Bool)?, (@Sendable () async -> Void)?) in
                asked.append((operationID, path))
                defer { during = nil }
                return (pictures.first { path.contains($0.key) }?.value, during)
            }
            if let work { await work() }
            if answer?.offline == true { throw URLError(.notConnectedToInternet) }
            guard let data = answer?.data else { return (HTTPResponse(status: .notFound), nil) }
            return (HTTPResponse(status: .ok, headerFields: [.contentType: "image/jpeg", .eTag: "\"\(data.count)\""]), HTTPBody(data))
        }
        let text = lock.withLock { () -> String? in asked.append((operationID, path)); return json[operationID] }
        if operationID == "listRecipes", let work = lock.withLock({ () -> (@Sendable () async -> Void)? in
            defer { duringList = nil }
            return duringList
        }) { await work() }
        if operationID == "deleteRecipeImage" { return (HTTPResponse(status: .noContent), nil) }
        if operationID == "deleteMeal" { return (HTTPResponse(status: .noContent), nil) }
        guard let text else { return (HTTPResponse(status: .internalServerError), nil) }
        return (HTTPResponse(status: .ok, headerFields: [.contentType: "application/json"]), HTTPBody(text))
    }
}

/// A picture of one colour; different sizes are different bytes.
private func picture(_ width: Int = 30, _ height: Int = 20) -> Data {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).jpegData(withCompressionQuality: 0.8) { ctx in
        UIColor.orange.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}

/// One at a time: the memory warning one test posts reaches every store in the app.
@MainActor @Suite(.serialized)
struct EtelPictureTests {
    private let transport = PictureTransport()
    private let mealId = UUID(), r1 = UUID(), r2 = UUID(), r3 = UUID()
    private var food: FoodClient { FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport)) }

    private func item(_ recipe: UUID?, source: String = "pantry") -> MealItem {
        MealItem(name: "Tétel", source: source, amount: 100, unit: "g", contribution: Macros(kcal: 100, p: 5, c: 10, f: 3), recipeId: recipe)
    }
    private func meal(_ items: [MealItem], photo: Bool = false) -> BoopCore.Meal {
        BoopCore.Meal(id: mealId, slot: "lunch", loggedAt: Date(), mealDate: "2026-11-13", title: "Étel",
                      macros: Macros(kcal: 500, p: 30, c: 50, f: 15), score: 0.8, items: items, hasPhoto: photo)
    }
    private func wire(_ id: UUID?) -> String { id.map { "\"\($0.uuidString.lowercased())\"" } ?? "null" }

    /// A day with one meal per entry: its recipe lines, and whether it has a photo.
    private func scriptDay(_ meals: [(id: UUID, recipes: [UUID?], photo: Bool)]) {
        let rows = meals.map { m in
            let items = m.recipes.enumerated().map { n, r in
                #"{"source":"\#(r == nil ? "pantry" : "recipe")","recipeId":\#(wire(r)),"amount":1,"unit":"adag","lineOrder":\#(n),"name":"Tétel","contribution":{"kcal":100,"p":5,"c":10,"f":3}}"#
            }
            return #"{"id":\#(wire(m.id)),"slot":"lunch","loggedAt":"2026-11-13T12:40:00+01:00","mealDate":"2026-11-13","title":"Étel","macros":{"kcal":500,"p":30,"c":50,"f":15},"score":{"value":0.8},"items":[\#(items.joined(separator: ","))],"hasPhoto":\#(m.photo)}"#
        }
        transport.on("getFuelDay", #"{"date":"2026-11-13","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[\#(rows.joined(separator: ","))],"skippedKcal":0}"#)
        transport.on("getFuelPlan", #"{"date":"2026-11-13","windows":[],"remaining":{"kcal":2400,"p":150,"c":260,"f":70}}"#)
    }

    private func scriptRecipes(_ recipes: [(id: UUID, image: Bool)]) {
        let rows = recipes.map { r in
            #"{"id":\#(wire(r.id)),"name":"Recept","category":"lunch","servings":2,"tags":[],"starred":false,"role":"standard","createdDate":"2026-10-01","novaDominant":1,"macros":{"kcal":960,"p":92,"c":40,"f":44},"mezoFit":{"score":0.78,"fitsFor":[]},"timesLogged":3,"avgScore":0,"lastLogged":"—","ingredients":[],"steps":[],"hasImage":\#(r.image)}"#
        }
        transport.on("listRecipes", #"{"recipes":[\#(rows.joined(separator: ","))]}"#)
    }

    private func menuMeal(_ recipe: String?) throws -> EvadMenuMeal {
        let id = recipe.map { "\"\($0)\"" } ?? "null"
        return try JSONDecoder().decode(EvadMenuMeal.self, from: Data(#"{"id":"m1","slot":"lunch","recipeId":\#(id),"name":"Ebéd"}"#.utf8))
    }

    // MARK: - Which picture a meal wears

    @Test func ownPhotoWins() async throws {
        scriptDay([(mealId, [r1], true)])
        transport.picture(mealId, picture(50, 20)); transport.picture(r1, picture(30, 20))
        scriptRecipes([(r1, true)])
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        await store.load(food: food, now: Date())
        #expect(store.recipeImages[r1]?.size.width == 30)
        #expect(store.picture(of: meal([item(r1)], photo: true))?.size.width == 50)
    }

    @Test func oneRecipeMealWearsItsRecipePhoto() async {
        transport.picture(r1, picture()); scriptRecipes([(r1, true)])
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        #expect(store.picture(of: meal([item(r1, source: "recipe")])) != nil)
        #expect(store.picture(of: meal([item(r1), item(r1)])) != nil)
    }

    @Test func twoRecipesOrAnExtraFoodGetNoRecipePhoto() async {
        transport.picture(r1, picture()); transport.picture(r2, picture()); scriptRecipes([(r1, true), (r2, true)])
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        #expect(store.recipeImages.count == 2)
        #expect(store.picture(of: meal([item(r1), item(r2)])) == nil)
        #expect(store.picture(of: meal([item(r1), item(nil)])) == nil)
        #expect(store.picture(of: meal([item(nil), item(r1)])) == nil)
        #expect(store.picture(of: meal([])) == nil)
    }

    /// The meal page's head: the own photo's large picture, else the one recipe's; a mixed meal has none (the sky).
    @Test func theMealHeadAsksForTheRightLargePicture() async {
        let store = EtelStore.isolated()
        let own = meal([item(r1)], photo: true)
        #expect(store.largeKey(of: own) == .meal(own.id))
        #expect(store.largeKey(of: meal([item(r1, source: "recipe")])) == .recipe(r1))
        #expect(store.largeKey(of: meal([item(r1), item(r2)])) == nil)
        #expect(store.largeKey(of: meal([item(r1), item(nil)])) == nil)
        #expect(store.largeKey(of: meal([])) == nil)
    }

    @Test func aMealWithAnUnloadedOwnPhotoGetsNoRecipePhoto() async {
        transport.picture(r1, picture()); scriptRecipes([(r1, true)])
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        #expect(store.recipeImages[r1] != nil)
        #expect(store.picture(of: meal([item(r1)], photo: true)) == nil)
    }

    // MARK: - What is asked for

    @Test func maLoadsOnlyTheRecipePhotosItNeeds() async {
        scriptDay([(mealId, [r2, r2], false)])
        scriptRecipes([(r1, true), (r2, true), (r3, true)])
        for r in [r1, r2, r3] { transport.picture(r, picture()) }
        let store = EtelStore.isolated(), seen = Seen()
        transport.onceDuringTheList { @MainActor in seen.dayReady = store.day != nil && store.plan != nil && !store.loading }
        await store.load(food: food, now: Date())
        #expect(seen.dayReady)
        #expect(transport.count("listRecipes") == 1 && transport.count("getRecipeImage") == 1)
        #expect(store.recipeImages.keys.sorted() == [r2])
        #expect(store.recipesLoaded == false && store.recipes.isEmpty)
        // After the day: the list is never asked for before the day's own requests.
        let ops = transport.ops
        for first in ["getFuelDay", "getFuelPlan"] {
            #expect((ops.firstIndex(of: "listRecipes") ?? -1) > (ops.firstIndex(of: first) ?? .max))
        }
        // The answer is reused: the next load asks for no second list.
        await store.load(food: food, now: Date())
        #expect(transport.count("listRecipes") == 1)
    }

    @Test func maLoadsNoRecipesWithoutAOneRecipeMeal() async {
        scriptDay([(mealId, [r1, r2], false), (UUID(), [r1], true), (UUID(), [nil], false), (UUID(), [], false)])
        scriptRecipes([(r1, true), (r2, true)])
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        #expect(store.day?.meals.count == 4)
        #expect(transport.count("listRecipes") == 0 && transport.count("getRecipeImage") == 0)
    }

    @Test func aRecipeWithoutAPhotoCostsNoPictureRequest() async {
        scriptDay([(mealId, [r1], false)]); scriptRecipes([(r1, false)])
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        #expect(transport.count("listRecipes") == 1 && transport.count("getRecipeImage") == 0)
    }

    /// The day is on screen while the recipe list is still on its way, and a list that fails leaves it alone.
    @Test func theRecipeReadNeverFailsTheDayAndIsAskedForAgain() async {
        scriptDay([(mealId, [r1], false)])
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        #expect(store.day?.meals.count == 1 && store.dayProblem == nil && store.recipesProblem == nil)
        #expect(transport.count("listRecipes") == 1 && store.picture(of: meal([item(r1)])) == nil)
        scriptRecipes([(r1, true)]); transport.picture(r1, picture())
        await store.load(food: food, now: Date())
        #expect(store.picture(of: meal([item(r1)])) != nil)
    }

    @Test func theLightReadsLoadNoRecipePictures() async {
        scriptDay([(mealId, [r1], false)]); scriptRecipes([(r1, true)])
        let store = EtelStore.isolated()
        await store.loadDay(food: food, now: Date())
        await store.load(food: food, now: Date(), extras: false)
        #expect(store.day?.meals.count == 1 && transport.count("listRecipes") == 0)
    }

    @Test func theMenuLoadsOnlyItsOwnPhotos() async throws {
        scriptRecipes([(r1, true), (r2, true), (r3, true)])
        for r in [r1, r2, r3] { transport.picture(r, picture()) }
        let store = EtelStore.isolated()
        await store.loadMenuPictures([], food: food)
        #expect(transport.ops.isEmpty)
        await store.loadMenuPictures([r1, r3], food: food)
        #expect(transport.count("listRecipes") == 1 && transport.count("getRecipeImage") == 2)
        #expect(store.picture(of: try menuMeal(r1.uuidString.lowercased())) != nil)
        #expect(store.picture(of: try menuMeal(r2.uuidString.lowercased())) == nil)
        #expect(store.picture(of: try menuMeal(nil)) == nil)
        #expect(store.recipesLoaded == false)
    }

    // MARK: - Size and memory

    @Test func rowPicturesAreSmallAndLargeOnesAreLimited() async {
        scriptRecipes([(r1, true)]); transport.picture(r1, picture(1600, 800))
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        #expect(store.recipeImages[r1]?.size == CGSize(width: 420, height: 210))
        #expect(store.large(.recipe(r1)) == nil)
        await store.loadLarge(.recipe(r1), food: food)
        #expect(store.large(.recipe(r1))?.size == CGSize(width: 1400, height: 700))
        #expect(store.recipeImages[r1]?.size.width == 420)
    }

    @Test func onlyTheNewestSixLargePicturesStayAndAMemoryWarningDropsThem() async {
        let ids = (0..<7).map { _ in UUID() }
        for id in ids { transport.picture(id, picture()) }
        let store = EtelStore.isolated()
        for id in ids.prefix(6) { await store.loadLarge(.meal(id), food: food) }
        await store.loadLarge(.meal(ids[0]), food: food)            // opened again: the newest now
        await store.loadLarge(.meal(ids[6]), food: food)
        #expect(ids.map { store.large(.meal($0)) != nil } == [true, false, true, true, true, true, true])
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        #expect(ids.allSatisfy { store.large(.meal($0)) == nil })
        #expect(store.photos[ids[0]] != nil)
    }

    // MARK: - Replaced, deleted, failed

    @Test func aReplacedPhotoShowsTheNewPictureInBothSizes() async {
        scriptDay([(mealId, [], true)]); transport.picture(mealId, picture(30, 20))
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        await store.loadLarge(.meal(mealId), food: food)
        transport.picture(mealId, picture(50, 20))
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId]?.size.width == 50)
        #expect(store.large(.meal(mealId))?.size.width == 50)
    }

    @Test func aFailedPhotoIsTriedAgainAndAGonePhotoDisappears() async {
        scriptDay([(mealId, [], true)]); transport.picture(mealId, nil, offline: true)
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] == nil)
        transport.picture(mealId, picture())
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] != nil)
        transport.picture(mealId, nil, offline: true)               // no net: the picture stays
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] != nil)
        transport.picture(mealId, nil)                              // 404: it goes
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] == nil)
    }

    @Test func aPhotoTheFreshDayNoLongerHasDisappears() async {
        scriptDay([(mealId, [], true)]); transport.picture(mealId, picture())
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        await store.loadLarge(.meal(mealId), food: food)
        scriptDay([(mealId, [], false)])
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] == nil && store.large(.meal(mealId)) == nil)
    }

    @Test func anAnswerUnderWayDoesNotBringBackADeletedRecipePhoto() async {
        scriptRecipes([(r1, true)]); transport.picture(r1, picture())
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        transport.picture(r1, picture(50, 20))
        let id = r1
        transport.onceDuringAPicture { @MainActor in _ = await store.removeRecipeImage(id) }
        await store.loadLarge(.recipe(id), food: food)
        #expect(store.recipeImages[id] == nil && store.large(.recipe(id)) == nil)
    }

    @Test func anUploadedRecipePhotoIsSmallInTheRowAndWinsOverAnOlderAnswer() async {
        scriptRecipes([(r1, true)]); transport.picture(r1, picture(30, 20))
        transport.on("putRecipeImage", #"{"bytes":1,"width":1000,"height":500}"#)
        let store = EtelStore.isolated()
        await store.loadRecipes(food: food)
        await store.loadLarge(.recipe(r1), food: food)
        let id = r1, fresh = picture(1000, 500)
        transport.picture(r1, picture(50, 20))                      // an answer from before the upload
        transport.onceDuringAPicture { @MainActor in _ = await store.setRecipeImage(fresh, recipeId: id) }
        await store.loadRecipes(food: food)
        #expect(store.recipeImages[id]?.size == CGSize(width: 420, height: 210))
        #expect(store.large(.recipe(id))?.size == CGSize(width: 1000, height: 500))
    }

    /// Receptek's list fails (no net): the recipe pictures Ma already wears stay. A list that comes drops a gone recipe's.
    @Test func aFailedRecipeListKeepsMasPicturesAndAFreshOneDropsAGoneRecipe() async {
        scriptDay([(mealId, [r1], false)]); scriptRecipes([(r1, true)]); transport.picture(r1, picture())
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        await store.loadLarge(.recipe(r1), food: food)
        transport.on("listRecipes", nil)
        await store.loadRecipes(food: food)
        #expect(store.recipesProblem != nil && store.picture(of: meal([item(r1)])) != nil)
        scriptRecipes([(r2, false)])
        await store.loadRecipes(food: food)
        #expect(store.picture(of: meal([item(r1)])) == nil && store.large(.recipe(r1)) == nil)
    }

    /// A picture the server confirmed while the recipe list was on its way is not taken for a missing one.
    @Test func aPictureConfirmedDuringTheListReadIsKept() async {
        scriptRecipes([(r1, true)]); transport.picture(r1, picture())
        let store = EtelStore.isolated(), id = r1, food = food
        transport.onceDuringTheList { await store.loadLarge(.recipe(id), food: food) }
        await store.loadMenuPictures([r1], food: food)
        #expect(store.recipeImages[r1] != nil && store.large(.recipe(r1)) != nil)
    }

    // MARK: - Stored first

    @Test func aStoredPhotoShowsBeforeTheServerAnswersAndOffline() async throws {
        let directory = URL.temporaryDirectory.appendingPathComponent("etel-kepek-\(UUID().uuidString)", isDirectory: true)
        let photos = FoodPhotoStore()
        await photos.use(directory: directory)
        await photos.save(StoredFoodPhoto(data: picture(30, 20), etag: "\"a\""), for: .meal(mealId), in: directory)
        await photos.save(StoredFoodPhoto(data: picture(40, 20), etag: "\"b\""), for: .recipe(r1), in: directory)
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport, photos: photos), photos: photos)
        scriptDay([(mealId, [], true), (UUID(), [r1], false)])
        transport.picture(mealId, picture(50, 20))
        let store = EtelStore.isolated(), id = mealId
        let before = Seen()
        transport.onceDuringAPicture { @MainActor in before.width = store.photos[id]?.size.width }
        await store.load(food: food, now: Date())
        #expect(before.width == 30)
        #expect(store.photos[id]?.size.width == 50)
        // The recipe list did not come (no net): the stored recipe picture is still worn.
        #expect(store.picture(of: meal([item(r1)]))?.size.width == 40)
        // The list says the photo is gone: so is its stored copy.
        scriptRecipes([(r1, false)])
        await store.load(food: food, now: Date())
        #expect(store.picture(of: meal([item(r1)])) == nil)
        #expect(await food.storedPhoto(.recipe(r1)) == nil)
    }

    private func storedFood(meal photo: Data) async -> FoodClient {
        let directory = URL.temporaryDirectory.appendingPathComponent("etel-kepek-\(UUID().uuidString)", isDirectory: true)
        let photos = FoodPhotoStore()
        await photos.use(directory: directory)
        await photos.save(StoredFoodPhoto(data: photo, etag: "\"a\""), for: .meal(mealId), in: directory)
        return FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport, photos: photos), photos: photos)
    }

    /// The photo was removed (here or on another device): the day says so, and the phone's copy goes too.
    @Test func aMealWithoutAPhotoForgetsItsStoredCopy() async {
        let food = await storedFood(meal: picture(30, 20))
        scriptDay([(mealId, [], false)])
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        #expect(store.photos[mealId] == nil)
        #expect(await food.storedPhoto(.meal(mealId)) == nil)
    }

    /// A meal deleted here takes its stored photo with it, so nothing of it stays on the phone.
    @Test func aDeletedMealForgetsItsStoredPhoto() async throws {
        let food = await storedFood(meal: picture(30, 20))
        scriptDay([(mealId, [], true)])
        transport.picture(mealId, picture(50, 20))
        let store = EtelStore.isolated()
        await store.load(food: food, now: Date())
        let meal = try #require(store.day?.meals.first { $0.id == mealId })
        #expect(store.removeLocally(meal))
        #expect(await store.commitDelete(mealId) == nil)
        #expect(await food.storedPhoto(.meal(mealId)) == nil)
    }
}

@MainActor private final class Seen { var width: CGFloat?; var dayReady = false }
