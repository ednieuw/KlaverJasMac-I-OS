import Testing
import Foundation
import Combine
@testable import KlaverjasApp
@testable import KlaverjasKit

/// Het model is van `@Observable` (iOS 17) naar `ObservableObject` gegaan, zodat
/// de app vanaf iOS 16 draait. Bij `@Observable` volgt SwiftUI de eigenschappen
/// zelf; nu moet het model zeggen dat er iets verandert. Vergeet je één
/// `@Published`, dan bouwt alles nog steeds en blijft het scherm stilstaan —
/// vandaar deze proef.
@Suite(.serialized)
@MainActor
struct ObservatieTests {
    /// Telt hoe vaak het model zegt dat er iets gaat veranderen.
    private func teller(_ model: SpelModel) -> (get: () -> Int, houd: AnyCancellable) {
        let doos = Doos()
        let abo = model.objectWillChange.sink { _ in doos.n += 1 }
        return ({ doos.n }, abo)
    }

    private final class Doos { var n = 0 }

    @Test("Elke schakelaar laat het scherm bijwerken")
    func schakelaarsMelden() {
        let model = losModel()
        let (aantal, abo) = teller(model)
        defer { abo.cancel() }

        var verwacht = 0
        func stap(_ naam: String, _ doe: () -> Void) {
            doe()
            verwacht += 1
            #expect(aantal() >= verwacht, "\(naam) meldde geen wijziging")
        }

        stap("demo") { model.demo.toggle() }
        stap("openKaart") { model.openKaart.toggle() }
        stap("automatisch") { model.automatisch.toggle() }
        stap("zoektZuid") { model.zoektZuid.toggle() }
        stap("zoektNoord") { model.zoektNoord.toggle() }
        stap("engels") { model.engels = !model.engels }
        stap("snel") { model.snel.toggle() }
    }

    @Test("Een nieuwe stand op tafel laat het scherm bijwerken")
    func toonMeldt() {
        let model = losModel()
        let (aantal, abo) = teller(model)
        defer { abo.cancel() }

        var v = SpelView()
        v.status = "slag 3"
        model.toon(v)
        #expect(aantal() > 0, "een nieuwe stand meldde geen wijziging")
        #expect(model.view.status == "slag 3")

        let voor = aantal()
        model.zetTekst("iets anders")
        #expect(aantal() > voor, "de balktekst meldde geen wijziging")
    }

    @Test("De taalknop schrijft door naar Taal")
    func taalDoorschrijven() {
        let model = losModel()
        let oud = Taal.engels
        defer { Taal.engels = oud }

        model.engels = true
        #expect(Taal.engels, "de taal van de speellogica ging niet mee")
        model.engels = false
        #expect(!Taal.engels)
    }
}

/// Een sleutelkast in het geheugen: een toets laat zo niets achter in de echte
/// instellingen van wie hem draait.
final class Kladkast: Sleutelkast {
    private var inhoud: [String: Any] = [:]
    func data(forKey sleutel: String) -> Data? { inhoud[sleutel] as? Data }
    func set(_ waarde: Any?, forKey sleutel: String) { inhoud[sleutel] = waarde }
    func removeObject(forKey sleutel: String) { inhoud[sleutel] = nil }
}

/// Een model met een eigen kladkast, los van alles.
@MainActor
func losModel() -> SpelModel {
    SpelModel(bewaarplaats: Bewaarplaats(opslag: Kladkast()))
}
