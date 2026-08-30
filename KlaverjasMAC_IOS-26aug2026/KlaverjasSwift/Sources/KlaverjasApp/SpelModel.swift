import Foundation
import Observation
import KlaverjasKit

/// Waar het scherm op dit moment op wacht.
public enum Modus: Sendable, Equatable {
    case wachten      // de computer is aan zet
    case kiesKaart    // de speler moet een kaart aanklikken
    case kiesTroef    // de speler moet een troefkleur kiezen
    case verder       // klik of toets om door te gaan
}

/// Een doosje voor de menuschakelaars dat vanaf twee kanten benaderd wordt: het
/// scherm schrijft erin, de speeltaak leest eruit. Een slot is hier genoeg —
/// het gaat om twee jaknikkers.
final class Schakelaars: @unchecked Sendable {
    private let slot = NSLock()
    private var waarde = Instellingen()

    var huidig: Instellingen {
        get { slot.lock(); defer { slot.unlock() }; return waarde }
        set { slot.lock(); waarde = newValue; slot.unlock() }
    }
}

/// Wat de brug moet weten zonder naar de hoofdtaak te springen: of er snel
/// gespeeld wordt, en wanneer er voor het laatst getekend is.
///
/// Zonder dit vraagt de brug bij elke gelegde kaart twee keer iets aan het model,
/// en dat is een sprong naar de hoofdtaak. Bij snel spelen zijn dat er duizenden
/// per seconde, en dan gaat alle tijd naar het overleg in plaats van naar het
/// spel — de knop Stoppen reageert dan niet eens meer.
final class Tempo: @unchecked Sendable {
    private let slot = NSLock()
    private var snel = false
    private var laatst = ContinuousClock.now

    /// Hooguit vier keer per seconde tekenen, net als de Windows-versie doet.
    static let tekenpauze = Duration.milliseconds(250)

    var snelSpelen: Bool {
        get { slot.lock(); defer { slot.unlock() }; return snel }
        set { slot.lock(); snel = newValue; laatst = .now - Tempo.tekenpauze; slot.unlock() }
    }

    /// Hoort er na deze kaart een kijkpauze te komen? Bij snel spelen niet:
    /// er valt niets te volgen en het zou het spelen alleen ophouden.
    func magPauzeren() -> Bool { !snelSpelen }

    /// Mag er nu getekend worden? Buiten snel spelen altijd.
    func magTekenen() -> Bool {
        slot.lock()
        defer { slot.unlock() }
        if !snel { return true }
        let nu = ContinuousClock.now
        guard nu - laatst >= Tempo.tekenpauze else { return false }
        laatst = nu
        return true
    }
}

/// Het scherm praat met de speellogica via dit model. De speelloop draait op een
/// eigen taak en vraagt hier om invoer; het model zet die vraag om in iets wat
/// het scherm kan tonen, en wacht met een continuation tot er geklikt wordt.
/// `ObservableObject` en niet het nieuwere `@Observable`: dat laatste vraagt
/// iOS 17, en deze app draait vanaf iOS 16. Voor het scherm maakt het niets uit —
/// alleen de views moeten het model als `@StateObject` of `@ObservedObject`
/// vasthouden in plaats van als gewone eigenschap.
@MainActor
public final class SpelModel: ObservableObject {
    @Published public private(set) var view = SpelView()
    @Published public private(set) var modus: Modus = .wachten
    @Published public private(set) var tekst = ""

    /// Automatisch doorgaan na elke slag, zonder klikken.
    @Published public var automatisch = false

    /// Hoe lang een gelegde kaart blijft staan voordat de volgende volgt, als
    /// de computer beide kanten speelt. Zonder die pauze verschijnen alle vier
    /// de kaarten van een slag tegelijk en valt er niets te volgen.
    public static let demoPauze = Duration.milliseconds(450)

    /// Zoveel spellen achter elkaar en niet meer. Bij snel spelen haalt de
    /// computer er duizenden per minuut, en dan lopen de tellers een keer over —
    /// in de Windows-versie zijn het 32-bits gehele getallen, die bij ongeveer
    /// veertien miljoen spellen aan hun eind zijn. Een miljoen ligt daar ruim
    /// onder en is met de hand toch nooit te halen.
    public static let maxSpellen = 1_000_000

    /// Nederlands of Engels. Schrijft door naar Taal, waar zowel het scherm als
    /// de speellogica hun teksten vandaan halen.
    @Published public var engels: Bool = Taal.engels {
        didSet { Taal.engels = engels; bewaarVoorkeuren() }
    }

    @Published public var demo = false { didSet { schrijfSchakelaars() } }
    @Published public var openKaart = false { didSet { schrijfSchakelaars() } }

    /// Speelt deze kant volgens de zoekende speler in plaats van de vuistregels?
    /// Zuid staat standaard op doorrekenen en Noord op vuistregels, zodat een
    /// demo meteen de twee speelwijzen tegen elkaar zet.
    @Published public var zoektZuid = true { didSet { schrijfSchakelaars(); bewaarVoorkeuren() } }
    @Published public var zoektNoord = false { didSet { schrijfSchakelaars(); bewaarVoorkeuren() } }

    /// Snel spelen zonder kaarten: het SDEMO uit het origineel, waar het tekenen
    /// werd overgeslagen. Er valt dan niets te klikken, dus de computer speelt
    /// beide kanten en er wordt niet gewacht.
    @Published public var snel = false {
        didSet {
            guard snel != oldValue else { return }
            tempo.snelSpelen = snel
            if snel {
                demo = true
                // Stond het spel op een kaart van de speler te wachten, dan
                // blijft het daar staan: in het snelscherm zijn de kaarten weg
                // en valt er niets meer aan te tikken. Daarom niet doorgaan met
                // dit spel maar een nieuw beginnen, met de computer aan beide
                // kanten. De tellingen gaan eerst naar de bewaarplaats en komen
                // daar meteen weer uit, dus die blijven staan.
                naarDeAchtergrond()
                start()
            }
        }
    }

    private let schakelaars = Schakelaars()
    let tempo = Tempo()
    private var taak: Task<Void, Never>?

    /// Waar de tellingen blijven staan tussen twee keer opstarten.
    private let bewaarplaats: Bewaarplaats
    /// Wanneer er voor het laatst weggeschreven is. Bij snel spelen komen er
    /// duizenden spellen per minuut voorbij; dan is één keer per seconde genoeg.
    private var laatstBewaard = ContinuousClock.now
    private static let bewaarpauze = Duration.seconds(1)

    private var kaartAntwoord: CheckedContinuation<(naam: Teken, kleur: Int), Never>?
    private var troefAntwoord: CheckedContinuation<Int, Never>?
    private var verderAntwoord: CheckedContinuation<Void, Never>?

    public init(bewaarplaats: Bewaarplaats = Bewaarplaats()) {
        self.bewaarplaats = bewaarplaats
        // De keuzes van de vorige keer terugzetten. Rechtstreeks in de opslag
        // schrijven kan niet: `didSet` draait niet in een init, dus de taal moet
        // er hier met de hand bij.
        if let v = bewaarplaats.leesVoorkeuren() {
            zoektZuid = v.zoektZuid
            zoektNoord = v.zoektNoord
            engels = v.engels
            Taal.engels = v.engels
        }
        schrijfSchakelaars()
    }

    /// Alleen wat de speler zelf gekozen heeft; niet de schakelaars die bij
    /// deze ene zitting horen.
    private func bewaarVoorkeuren() {
        bewaarplaats.schrijfVoorkeuren(
            Bewaarplaats.Voorkeuren(zoektZuid: zoektZuid, zoektNoord: zoektNoord,
                                    engels: engels))
    }

    private func schrijfSchakelaars() {
        schakelaars.huidig = Instellingen(demo: demo, openKaart: openKaart,
                                          zoektZuid: zoektZuid, zoektNoord: zoektNoord)
    }

    // ------------------------------------------------------------ starten

    /// Start een nieuwe partij; een lopende partij wordt eerst afgebroken.
    public func start(zaad: Int? = nil) {
        stop()
        schrijfSchakelaars()

        let brug = Brug(model: self, tempo: tempo)
        let doos = schakelaars
        // De tellingen van de vorige keer gaan mee de motor in voordat hij
        // begint; daarna is hij van zijn eigen taak en schrijft niemand er meer
        // van buitenaf in.
        let begin = bewaarplaats.lees()
        taak = Task.detached(priority: .userInitiated) {
            let spel = KjSpel(ui: brug, zaad: zaad,
                              instellingen: { doos.huidig }, beginStatistiek: begin)
            await spel.loop()
        }
    }

    /// Alles op nul: de bewaarde tellingen weg en opnieuw beginnen. De motor
    /// wordt daarvoor opnieuw opgezet, zodat er niemand van buitenaf in zijn
    /// tellers hoeft te schrijven terwijl hij draait.
    public func wisStatistiek() {
        // Volgorde telt. `stop()` legt de stand nog één keer vast, en `start()`
        // roept `stop()` aan — wis je eerst en start je daarna, dan schrijft dat
        // de zojuist gewiste tellingen meteen terug. Daarom eerst de motor stil,
        // dan de momentopname leegmaken zodat er niets meer te bewaren valt, en
        // pas dan wissen en opnieuw beginnen.
        stop()
        view = SpelView()
        bewaarplaats.wis()
        start()
    }

    /// De stand wegschrijven. Aan het eind van een spel, en verder hooguit één
    /// keer per seconde.
    private func bewaarAlsHetTijdIs(_ v: SpelView, meteen: Bool = false) {
        guard !v.statistiek.leeg else { return }
        let nu = ContinuousClock.now
        guard meteen || nu - laatstBewaard >= Self.bewaarpauze else { return }
        laatstBewaard = nu
        bewaarplaats.schrijf(v.statistiek)
    }

    public func stop() {
        bewaarAlsHetTijdIs(view, meteen: true)
        taak?.cancel()
        taak = nil
        // Een wachtende vraag moet losgelaten worden, anders blijft de taak
        // voor eeuwig in de continuation hangen.
        kaartAntwoord?.resume(returning: (naam: Teken.nul, kleur: 0)); kaartAntwoord = nil
        troefAntwoord?.resume(returning: 0); troefAntwoord = nil
        verderAntwoord?.resume(); verderAntwoord = nil
        modus = .wachten
    }

    // ------------------------------------------- vragen van de speelloop

    /// De regel bovenin zetten. Voor previews en schermafdrukken.
    public func zetTekst(_ t: String) { tekst = t }

    /// Het scherm in een vaste stand zetten zonder dat er een spel loopt.
    /// Alleen voor previews en schermafdrukken.
    public func zetModus(_ m: Modus) { modus = m }

    /// Een vaste toestand tonen. De speelloop gebruikt dit na elke zet; een
    /// preview of schermafdruk zet er een opgeslagen momentopname mee neer.
    public func toon(_ v: SpelView) {
        view = v
        modus = .wachten
        bewaarAlsHetTijdIs(v, meteen: v.spelUit && !snel)
        kijkOfHetGenoegIs()
    }

    /// Het scherm gaat naar de achtergrond, of de app wordt weggeveegd. Dit is
    /// het laatste moment waarop er nog iets bewaard kan worden.
    public func naarDeAchtergrond() {
        bewaarAlsHetTijdIs(view, meteen: true)
    }

    /// Speelt de computer beide kanten, dan houdt hij op zichzelf nooit op.
    /// Bij `maxSpellen` gaat de partij uit, zodat de tellers heel blijven.
    private func kijkOfHetGenoegIs() {
        guard demo else { return }
        let gespeeld = view.statistiek.spellen[0] + view.statistiek.spellen[1]
        guard gespeeld >= Int64(Self.maxSpellen) else { return }
        snel = false
        stop()
        tekst = Taal.snelKlaar(Int(gespeeld))
    }

    func vraagKaart(_ v: SpelView) async -> (naam: Teken, kleur: Int) {
        view = v
        tekst = v.melding.isEmpty ? v.status : v.melding
        modus = .kiesKaart
        return await withCheckedContinuation { c in kaartAntwoord = c }
    }

    func vraagTroef(_ v: SpelView) async -> Int {
        view = v
        tekst = v.status
        modus = .kiesTroef
        return await withCheckedContinuation { c in troefAntwoord = c }
    }

    func vraagVerder(_ v: SpelView, _ melding: String) async {
        view = v
        tekst = melding
        if snel {
            modus = .wachten
            return
        }
        if automatisch {
            modus = .wachten
            try? await Task.sleep(for: .milliseconds(900))
            return
        }
        modus = .verder
        await withCheckedContinuation { c in verderAntwoord = c }
    }

    // --------------------------------------------------- antwoord geven

    /// De speler klikte op een kaart.
    public func klik(_ kaart: KaartView) {
        guard modus == .kiesKaart, let c = kaartAntwoord else { return }
        kaartAntwoord = nil
        modus = .wachten
        c.resume(returning: (naam: kaart.naam, kleur: kaart.kleur))
    }

    /// De speler koos een troefkleur (0..3).
    public func kiesTroef(_ kleur: Int) {
        guard modus == .kiesTroef, let c = troefAntwoord else { return }
        troefAntwoord = nil
        modus = .wachten
        c.resume(returning: kleur)
    }

    /// Klik of toets om verder te gaan.
    public func gaVerder() {
        guard modus == .verder, let c = verderAntwoord else { return }
        verderAntwoord = nil
        modus = .wachten
        c.resume()
    }

    /// Wordt er op dit moment een kaart van je gevraagd?
    ///
    /// Dit is de poort voor het aantikken, en die staat bewust wijder open dan
    /// `magKlikken`. Tik je op de verkeerde stapel, dan hoort de speelloop dat
    /// te zeggen — "die kaart ligt op tafel" — en dat kan alleen als de tik hem
    /// bereikt. Weigerde het scherm de tik zelf, dan gebeurde er helemaal niets
    /// en bleef de speler in het duister.
    public func neemtTik() -> Bool { modus == .kiesKaart }

    /// Licht deze stapel op? Bij uitkomen mag je kiezen tussen je hand en je
    /// tafel; daarna licht alleen de stapel op die aan de beurt is. Alleen voor
    /// het tekenen — voor het aantikken geldt `neemtTik()`.
    public func magKlikken(_ uitHand: Bool) -> Bool {
        guard modus == .kiesKaart else { return false }
        if view.slag.isEmpty { return true }
        return uitHand ? view.aanZet == Pos.handZuid : view.aanZet == Pos.tafelZuid
    }
}

/// De vertaling van de vier vragen van de speelloop naar het model. Een aparte
/// struct omdat de speelloop op een andere taak draait: dit is het enige stukje
/// dat de grens over gaat.
struct Brug: KjUi {
    let model: SpelModel
    let tempo: Tempo

    func toon(_ view: SpelView) async {
        // Bij snel spelen niet elke kaart doorgeven: dat zou de hoofdtaak
        // volledig bezet houden. Het scherm laat toch alleen een teller zien.
        guard tempo.magTekenen() else { return }
        await model.toon(view)
        // De pauze hoort hier en niet in de speelloop: het is een kwestie van
        // kijken, niet van spelen. De engine zelf blijft er vrij van, en de
        // toetsen die hem nalopen draaien dus op volle snelheid.
        guard tempo.magPauzeren() else { return }
        if await model.demo {
            try? await Task.sleep(for: SpelModel.demoPauze)
        }
    }

    func kiesKaart(_ view: SpelView) async -> (naam: Teken, kleur: Int) {
        await model.vraagKaart(view)
    }

    func kiesTroef(_ view: SpelView) async -> Int {
        await model.vraagTroef(view)
    }

    func verder(_ view: SpelView, _ tekst: String) async {
        await model.vraagVerder(view, tekst)
    }
}
