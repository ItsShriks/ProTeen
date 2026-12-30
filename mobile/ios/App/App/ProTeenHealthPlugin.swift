import Capacitor
import HealthKit
import UIKit

/// Saves the nutrition of meals that were eaten and water to Apple Health.
/// Reads water from other apps for the total and, if turned on in Settings, nutrition for suggestions and goals.
@objc(ProTeenHealthPlugin)
public class ProTeenHealthPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ProTeenHealthPlugin"
    public let jsName = "ProTeenHealth"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "logMeal", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openNutrition", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "logWater", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "readWater", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "readNutrition", returnType: CAPPluginReturnPromise)
    ]

    private let store = HKHealthStore()

    /// ProTeen's nutrient -> Health type and unit
    private static let nutrients: [(key: String, type: HKQuantityType, unit: HKUnit)] = [
        ("kcal", HKQuantityType(.dietaryEnergyConsumed), .kilocalorie()),
        ("protein_g", HKQuantityType(.dietaryProtein), .gram()),
        ("fat_g", HKQuantityType(.dietaryFatTotal), .gram()),
        ("carbs_g", HKQuantityType(.dietaryCarbohydrates), .gram()),
        ("iron_mg", HKQuantityType(.dietaryIron), .gramUnit(with: .milli)),
        ("fiber_g", HKQuantityType(.dietaryFiber), .gram()),
        ("satfat_g", HKQuantityType(.dietaryFatSaturated), .gram()),
        ("sugar_g", HKQuantityType(.dietarySugar), .gram()),
        ("sodium_mg", HKQuantityType(.dietarySodium), .gramUnit(with: .milli)),
        ("calcium_mg", HKQuantityType(.dietaryCalcium), .gramUnit(with: .milli)),
        ("potassium_mg", HKQuantityType(.dietaryPotassium), .gramUnit(with: .milli)),
        ("magnesium_mg", HKQuantityType(.dietaryMagnesium), .gramUnit(with: .milli)),
        ("zinc_mg", HKQuantityType(.dietaryZinc), .gramUnit(with: .milli)),
        ("vitamin_c_mg", HKQuantityType(.dietaryVitaminC), .gramUnit(with: .milli)),
        ("vitamin_b12_ug", HKQuantityType(.dietaryVitaminB12), .gramUnit(with: .micro))
    ]
    private static let water = HKQuantityType(.dietaryWater)
    private static let millilitre = HKUnit.literUnit(with: .milli)

    /// {id, title, at, eaten, nutrition}. The id makes saving twice harmless and lets a meal be removed again.
    @objc func logMeal(_ call: CAPPluginCall) {
        guard let id = call.getString("id"), let title = call.getString("title"), let at = call.getDouble("at"),
              let nutrition = call.getObject("nutrition") else {
            call.reject("Invalid meal")
            return
        }
        guard HKHealthStore.isHealthDataAvailable() else {
            call.reject("Apple Health isn't available on this device.")
            return
        }
        let eaten = call.getBool("eaten") ?? true
        let date = Date(timeIntervalSince1970: at / 1000)

        Task {
            do {
                try await store.requestAuthorization(toShare: Set(Self.nutrients.map { $0.type }), read: [])
                let allowed = Self.nutrients.filter { store.authorizationStatus(for: $0.type) == .sharingAuthorized }
                guard !allowed.isEmpty else {
                    call.reject("Health access is off. In the Health app, tap your picture > Apps > ProTeen to turn it on.", "DENIED")
                    return
                }
                try await remove(id, types: allowed.map { $0.type })
                if eaten {
                    let samples = allowed.compactMap { nutrient -> HKQuantitySample? in
                        guard let value = (nutrition[nutrient.key] as? NSNumber)?.doubleValue, value > 0 else { return nil }
                        return HKQuantitySample(
                            type: nutrient.type, quantity: HKQuantity(unit: nutrient.unit, doubleValue: value),
                            start: date, end: date,
                            metadata: [HKMetadataKeyFoodType: title, HKMetadataKeyExternalUUID: id])
                    }
                    guard !samples.isEmpty else {
                        call.reject("\(title) has no nutrition values to save.")
                        return
                    }
                    try await store.save(samples)
                }
                call.resolve()
            } catch {
                call.reject(error.localizedDescription)
            }
        }
    }

    /// {id, ml, at} saves a drink, {id, remove: true} takes it out again
    @objc func logWater(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { return call.reject("Invalid drink") }
        guard HKHealthStore.isHealthDataAvailable() else { return call.reject("Apple Health isn't available on this device.") }
        let removing = call.getBool("remove") ?? false
        let ml = call.getDouble("ml") ?? 0, at = call.getDouble("at") ?? 0
        Task {
            do {
                try await store.requestAuthorization(toShare: [Self.water], read: [Self.water])
                guard store.authorizationStatus(for: Self.water) == .sharingAuthorized else {
                    call.reject("Saved in ProTeen only. To add water to Health, open Health, tap your picture > Apps > ProTeen.", "DENIED")
                    return
                }
                try await remove(id, types: [Self.water])
                if !removing {
                    let date = Date(timeIntervalSince1970: at / 1000)
                    try await store.save(HKQuantitySample(
                        type: Self.water, quantity: HKQuantity(unit: Self.millilitre, doubleValue: ml),
                        start: date, end: date, metadata: [HKMetadataKeyExternalUUID: id]))
                }
                call.resolve()
            } catch {
                call.reject(error.localizedDescription)
            }
        }
    }

    /// {from, to}: water that other apps saved. Answers {drinks: [{at, ml, source}]}.
    @objc func readWater(_ call: CAPPluginCall) {
        guard HKHealthStore.isHealthDataAvailable(), let from = call.getDouble("from"), let to = call.getDouble("to") else {
            return call.resolve(["drinks": []])
        }
        Task {
            do {
                try await store.requestAuthorization(toShare: [Self.water], read: [Self.water])
                let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                    HKQuery.predicateForSamples(
                        withStart: Date(timeIntervalSince1970: from / 1000), end: Date(timeIntervalSince1970: to / 1000)),
                    NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: .default()))
                ])
                let samples = try await HKSampleQueryDescriptor(
                    predicates: [.quantitySample(type: Self.water, predicate: predicate)],
                    sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store)
                let drinks: [JSObject] = samples.map { sample in
                    [
                        "at": sample.startDate.timeIntervalSince1970 * 1000,
                        "ml": sample.quantity.doubleValue(for: Self.millilitre).rounded(),
                        "source": sample.sourceRevision.source.name
                    ]
                }
                call.resolve(["drinks": drinks])
            } catch {
                call.reject(error.localizedDescription)
            }
        }
    }

    /// {from, to}: the six nutrients with a goal. Answers {entries: [{at, own, key, value}]}.
    @objc func readNutrition(_ call: CAPPluginCall) {
        guard HKHealthStore.isHealthDataAvailable() else { return call.reject("Apple Health isn't available on this device.") }
        guard let from = call.getDouble("from"), let to = call.getDouble("to") else { return call.reject("Invalid period") }
        let wanted = Self.nutrients.prefix(6)
        Task {
            do {
                // iOS only shows this the first time
                try await store.requestAuthorization(toShare: [], read: Set(wanted.map { $0.type }))
                let period = HKQuery.predicateForSamples(
                    withStart: Date(timeIntervalSince1970: from / 1000), end: Date(timeIntervalSince1970: to / 1000))
                var entries: [JSObject] = []
                for nutrient in wanted {
                    let samples = try await HKSampleQueryDescriptor(
                        predicates: [.quantitySample(type: nutrient.type, predicate: period)],
                        sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store)
                    for sample in samples {
                        entries.append([
                            "at": sample.startDate.timeIntervalSince1970 * 1000,
                            "own": sample.sourceRevision.source == HKSource.default(),
                            "key": nutrient.key,
                            "value": sample.quantity.doubleValue(for: nutrient.unit)
                        ])
                    }
                }
                call.resolve(["entries": entries])
            } catch {
                call.reject(error.localizedDescription)
            }
        }
    }

    /// Opens the Nutrition category in the Health app. Apple doesn't document this link,
    /// so if it ever stops working, Health opens on its start page instead.
    @objc func openNutrition(_ call: CAPPluginCall) {
        let links = ["x-apple-health://CategoryType/HKDisplayCategoryIdentifierNutrition", "x-apple-health://"]
        Task { @MainActor in
            for link in links {
                if let url = URL(string: link), await UIApplication.shared.open(url) {
                    call.resolve()
                    return
                }
            }
            call.reject("The Health app couldn't be opened.")
        }
    }

    private func remove(_ id: String, types: [HKQuantityType]) async throws {
        let own = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(from: .default()),
            HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [id])
        ])
        for type in types {
            do {
                _ = try await store.deleteObjects(of: type, predicate: own)
            } catch let error as HKError where error.code == .errorNoData {
                continue // nothing saved for this meal yet
            }
        }
    }
}
