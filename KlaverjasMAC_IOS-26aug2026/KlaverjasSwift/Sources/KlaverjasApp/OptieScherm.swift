import SwiftUI
import KlaverjasKit

/// De schakelaars uit het menu Opties, als eigen blad.
///
/// Op een telefoon is er in de knoppenbalk geen ruimte voor vier schakelaars
/// naast elkaar. Bewust géén `Menu`: dat leunt op een stuk UIKit dat zichzelf
/// in de SwiftUI-hiërarchie hangt, wat een waarschuwing over
/// `_UIReparentingView` in de foutmeldingen oplevert. Een blad met gewone
/// knoppen doet hetzelfde en blijft van onszelf.
public struct OptieScherm: View {
    @ObservedObject var model: SpelModel
    let sluit: () -> Void

    /// Voor de kaartjes van de vorige slag. Op een telefoon is er geen paneel,
    /// dus staan die hier.
    let beelden: Kaartbeelden?
    let displayScale: CGFloat

    public init(model: SpelModel, beelden: Kaartbeelden? = nil,
                displayScale: CGFloat = 2, sluit: @escaping () -> Void) {
        self.model = model
        self.beelden = beelden
        self.displayScale = displayScale
        self.sluit = sluit
    }

    @State private var regelsOpen = false

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Taal.menuOpties.replacingOccurrences(of: "&", with: ""))
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Kleuren.geel)

            Schakelaar(Taal.menuDemo, aan: model.demo) { model.demo.toggle() }
            Schakelaar(Taal.menuOpenKaart, aan: model.openKaart) { model.openKaart.toggle() }
            Schakelaar(Taal.menuAuto, aan: model.automatisch) { model.automatisch.toggle() }
            Schakelaar(Taal.menuSnel, aan: model.snel) { model.snel.toggle() }

            Divider().overlay(Kleuren.geel.opacity(0.3))

            // Welke speelwijze elke kant gebruikt. Zuid telt alleen mee als de
            // computer die kant speelt; anders speel je zelf.
            Text(Taal.menuSpeelwijze)
                .fontWeight(.semibold)
                .foregroundStyle(Kleuren.geel)
            SpeelwijzeKeuze(kop: Taal.menuNoordSpeelt, zoekt: model.zoektNoord) {
                model.zoektNoord = $0
            }
            // Zuid alleen als de computer die kant speelt; anders speel je zelf
            // en valt er niets te kiezen.
            if model.demo {
                SpeelwijzeKeuze(kop: Taal.menuZuidSpeelt, zoekt: model.zoektZuid) {
                    model.zoektZuid = $0
                }
            }

            Divider().overlay(Kleuren.geel.opacity(0.3))

            HStack {
                Text(Taal.menuTaal.replacingOccurrences(of: "&", with: ""))
                    .fontWeight(.semibold)
                    .foregroundStyle(Kleuren.geel)
                Spacer()
                HStack(spacing: 0) {
                    taalKnop("NL", engelsAan: false)
                    taalKnop("EN", engelsAan: true)
                }
                .overlay(Rectangle().stroke(Kleuren.geel.opacity(0.45), lineWidth: 1))
            }

            VorigeSlagRij(view: model.view, beelden: beelden, displayScale: displayScale)

            Spacer(minLength: 8)

            HStack {
                Button(Taal.menuSpelregels) { regelsOpen = true }
                Spacer()
                Button(Taal.statSluiten, action: sluit)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .font(.system(size: 15))
        .padding(20)
        .frame(minWidth: 320, idealWidth: 380, maxWidth: 480,
               minHeight: 380, idealHeight: 560, maxHeight: 660)
        .background(Kleuren.paneel)
        .sheet(isPresented: $regelsOpen) {
            HandleidingScherm(engels: model.engels) { regelsOpen = false }
        }
#if os(iOS)
        // Een blad vult op een telefoon het hele scherm. Zonder deze laag
        // blijven er witte stroken boven en onder de inhoud staan, want de maat
        // hierboven is bedoeld voor het losse venster op de Mac.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Kleuren.paneel.ignoresSafeArea())
#endif
    }

    private func taalKnop(_ naam: String, engelsAan: Bool) -> some View {
        let gekozen = model.engels == engelsAan
        return Button { model.engels = engelsAan } label: {
            Text(naam)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(gekozen ? Kleuren.paneel : Kleuren.geel)
                .frame(width: 46, height: 26)
                .background(gekozen ? Kleuren.geel.opacity(0.85) : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// De speelwijze van één kant: de vuistregels van Ednieuw of het doorrekenen van
/// Ronlog. Zowel het optieblad als het paneel naast het speelveld gebruikt hem,
/// zodat de twee knoppen overal even breed zijn en hetzelfde aanvoelen.
struct SpeelwijzeKeuze: View {
    let kop: String
    let zoekt: Bool
    let kies: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(kop)
                .font(.system(size: 13))
                .foregroundStyle(Kleuren.geel.opacity(0.8))
            VStack(alignment: .leading, spacing: 0) {
                knop(Taal.menuAiEd, gekozen: !zoekt) { kies(false) }
                knop(Taal.menuAiLoggen, gekozen: zoekt) { kies(true) }
            }
            .overlay(Rectangle().stroke(Kleuren.geel.opacity(0.45), lineWidth: 1))
        }
    }

    private func knop(_ naam: String, gekozen: Bool,
                      doe: @escaping () -> Void) -> some View {
        Button(action: doe) {
            Text(naam)
                .font(.system(size: 13, weight: gekozen ? .bold : .regular))
                .foregroundStyle(gekozen ? Kleuren.paneel : Kleuren.geel)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .frame(height: 25)
                .background(gekozen ? Kleuren.geel.opacity(0.85) : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
