import Foundation
import KlaverjasKit

/// Waar de tellingen blijven staan als het spel dicht gaat.
///
/// Het origineel drukte ze bij het afsluiten af en gooide ze weg; op een telefoon
/// veeg je het spel tien keer per dag omhoog, en dan is een partij naar 1500 nooit
/// af te maken. Ze gaan als JSON in de gebruikersvoorkeuren — een paar honderd
/// bytes, en het werkt op iOS en macOS hetzelfde.
/// Waar de bewaarplaats zijn spullen kwijt kan. In het programma is dat
/// `UserDefaults`; een toets kan er iets in het geheugen voor in de plaats
/// zetten en laat dan niets op schijf achter.
public protocol Sleutelkast {
    func data(forKey sleutel: String) -> Data?
    func set(_ waarde: Any?, forKey sleutel: String)
    func removeObject(forKey sleutel: String)
}

extension UserDefaults: Sleutelkast {}

/// Bewust niet `Sendable`: `UserDefaults` is dat niet, en dit doosje wordt
/// alleen vanaf de hoofdtaak gebruikt — de motor komt er nooit bij.
public struct Bewaarplaats {
    private let sleutel = "klaverjas.statistiek.v1"
    private let sleutelVoorkeuren = "klaverjas.voorkeuren.v1"
    private let opslag: Sleutelkast

    public init(opslag: Sleutelkast = UserDefaults.standard) { self.opslag = opslag }

    /// Wat de speler zelf gekozen heeft en de volgende keer terug wil zien.
    ///
    /// Bewust niet demo, open kaart of snel spelen: die horen bij één zitting.
    /// In snel spelen opstarten omdat je dat gisteren aan had staan is geen
    /// prettige verrassing.
    public struct Voorkeuren: Codable, Equatable, Sendable {
        public var zoektZuid: Bool
        public var zoektNoord: Bool
        public var engels: Bool

        public init(zoektZuid: Bool, zoektNoord: Bool, engels: Bool) {
            self.zoektZuid = zoektZuid
            self.zoektNoord = zoektNoord
            self.engels = engels
        }
    }

    /// De bewaarde voorkeuren, of niets als er nog nooit iets gekozen is. Dan
    /// beslissen de standaardwaarden: Zuid rekent door, Noord speelt op
    /// vuistregels, en de taal volgt het apparaat.
    public func leesVoorkeuren() -> Voorkeuren? {
        guard let data = opslag.data(forKey: sleutelVoorkeuren) else { return nil }
        return try? JSONDecoder().decode(Voorkeuren.self, from: data)
    }

    public func schrijfVoorkeuren(_ v: Voorkeuren) {
        guard let data = try? JSONEncoder().encode(v) else { return }
        opslag.set(data, forKey: sleutelVoorkeuren)
    }

    /// De bewaarde tellingen, of niets als er nog nooit gespeeld is.
    public func lees() -> Statistiek? {
        guard let data = opslag.data(forKey: sleutel) else { return nil }
        // Een onleesbaar bestand is geen reden om niet te kunnen spelen: dan
        // begint de telling gewoon opnieuw.
        return try? JSONDecoder().decode(Statistiek.self, from: data)
    }

    public func schrijf(_ st: Statistiek) {
        guard let data = try? JSONEncoder().encode(st) else { return }
        opslag.set(data, forKey: sleutel)
    }

    /// Alleen de tellingen; de voorkeuren blijven staan. Wie zijn statistiek
    /// wist, wil niet ook zijn taal kwijt.
    public func wis() {
        opslag.removeObject(forKey: sleutel)
    }
}
