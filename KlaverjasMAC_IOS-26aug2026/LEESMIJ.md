# Klaverjas — de Mac-, iPad- en iPhone-versie

Bijgewerkt op 24 augustus 2026: de opdracht uit `OPDRACHT.md` is uitgevoerd. De
Swift-versie doet nu alles wat de Windows-versie doet.

## Wat er bij is gekomen

- **De zoekende speler.** `Referentie/CSharp-engine/ZoekAi.cs` is overgezet naar
  `KlaverjasSwift/Sources/KlaverjasKit/ZoekAi.swift`. Hij rekent zetten door in
  plaats van vuistregels toe te passen: elke eigen kaart wordt proefgespeeld, de
  tegenstander geeft zijn beste antwoord, en over zijn ene onbekende handkaart
  wordt gemiddeld.
- **Per kant kiezen wie er speelt** — Ednieuw met zijn vuistregels of Ronlog die
  doorrekent. Zowel in het paneel naast het speelveld als in het optieblad.
- **Snel spelen zonder kaarten**, om er duizenden spellen doorheen te jagen. De
  computer speelt dan beide kanten en er wordt nergens gewacht.
- **Een grens van een miljoen spellen**, zodat de tellers niet overlopen.
- **Een Xcode-project** in `Klaverjas/`, versie 1.1 (bouwnummer 1), dat voor
  zowel macOS als iOS bouwt.
- **iOS 16 als ondergrens** in plaats van iOS 17, zodat oudere toestellen mee
  kunnen. macOS blijft 14. Nagelopen op een iPad met iOS 16.7.
- **De tellingen blijven bewaard** over afsluiten en herstarten heen, met een
  knop **Wissen** in het statistiekenscherm.
- **Het troefteken voor de troefnaam**, ruiten en harten in rood.
- **De dichte kaart steekt verder uit**, zodat er net zoveel blauw te zien is
  als wit.
- **Bij snel spelen geen balk en geen standregel**: die remden alleen maar af,
  en de motor tekent daar nu hooguit vier keer per seconde.
- **De speelwijze van Zuid alleen in demo**, met Zuid standaard op Ronlog.
- **Speelwijze en taal blijven bewaard**; wissen raakt alleen de tellingen.
- **Een iPad dwars krijgt de stand rechts in een paneel**, net als de Mac.
- **De superroem wordt per kant geteld**, zodat je ziet waar hij viel.
- **Twee gebreken uit 1994 rechtgezet**: de troefkeuze van Noord las een vlag
  die niet van hem was, en het schudden gaf Zuid structureel betere kaarten.
  Daardoor had de kant Noord ruim drie punten per spel voordeel. Dat is weg.

De twee spelers heten in deze versie **Ednieuw** en **Ronlog**.

## Waaraan je ziet dat het klopt

Het bewijs is het toernooi: 500 spellen, zaad 1, elk twee keer gespeeld met de
kaarten omgedraaid. Alle acht getallen komen exact overeen met wat de C#-versie
op de Windows-machine oplevert:

```
                         Ednieuw    Ronlog
------------------------------------------
Spellen gewonnen             484       516
Punten totaal              93774     92216
Waarvan roem               17190     16800
Nat gegaan                   130       114
Pit gehaald                   44        23

Puntenaandeel      : Ednieuw 50.4%   Ronlog 49.6%
Spellen gewonnen   : Ednieuw 48.4%   Ronlog 51.6%
Afgebroken (verzaakt): 0
```

Dat zijn duizend spellen waarin elke zet van beide kanten gelijk viel. Eén
andere kaart zou alles daarna verschuiven, dus dit is een strengere toets dan
het kaartspoor.

Zelf na te rekenen:

```bash
cd KlaverjasSwift && swift run -c release toernooi 500 1
```

## De proeven

```bash
cd KlaverjasSwift && swift test
```

Zevenenvijftig proeven in achttien suites, alle groen (24 augustus 2026, ruim drie
minuten). Daaronder de twee die er het meest toe doen:

- **`SpoorTests`** — 200 spellen bij zaad 1, regel voor regel gelijk aan
  `spoor-csharp.txt`. Dat spoor is onaangetast: `zoekt[]` staat standaard uit,
  dus zonder dat je erom vraagt speelt de motor precies zoals hij deed.
- **`ZoekTests`** — het toernooi hierboven, plus 900 spellen met de zoeker aan
  één of aan beide kanten zonder één keer te verzaken.

## Bouwen

```bash
cd Klaverjas && open Klaverjas.xcodeproj
```

Het project verwijst naar `../KlaverjasSwift` als lokaal pakket. Beide
bestemmingen zijn nagelopen: **BUILD SUCCEEDED** voor macOS en voor iOS, en de
app is in de simulator gestart, een kaart gespeeld en het optieblad bediend.

## Wat iOS 16 kostte

`@Observable` en de toetsbediening bestaan pas vanaf iOS 17. Daarom:

- `SpelModel` is een gewone `ObservableObject` met `@Published` geworden, en de
  schermen houden hem vast als `@StateObject` of `@ObservedObject`. Vergeet je
  daar één `@Published`, dan bouwt alles nog steeds en blijft het scherm
  stilstaan — `ObservatieTests` bewaakt dat, en die proef is met een negatieve
  controle nagegaan.
- `.focusable()`, `.focusEffectDisabled()` en `.onKeyPress` zitten achter
  `if #available(iOS 17.0, macOS 14.0, *)`. Op de Mac werken de toetsen K, S, R
  en H voor de troefkleur dus gewoon; een iPhone met iOS 16 speelt met de vinger.

De schermen zijn daarna pixel voor pixel vergeleken met die van ervoor: geen
enkel verschil.

## Voor het kopiëren: gooi `.build` weg

Xcode en `swift test` maken in `KlaverjasSwift/` een map `.build` aan. Die is
goed voor ruim **vijfduizend bestandjes en vierhonderd megabyte** — meer dan
honderd keer de rest bij elkaar — en maakt kopiëren of uploaden tot een marteling.

Hij bevat niets wat je moet bewaren; hij wordt bij de eerstvolgende build
vanzelf opnieuw gemaakt.

```bash
rm -rf KlaverjasSwift/.build KlaverjasSwift/.swiftpm
```

Daarna is de hele map **3 MB in 108 bestanden**. Er staat een `.gitignore` die
`.build`, `.swiftpm`, `DerivedData` en `xcuserdata` buiten de deur houdt, dus
GitHub Desktop laat ze vanzelf al staan.

## Inhoud

```
LEESMIJ.md                        dit bestand
OPDRACHT.md                       de opdracht die hiermee is uitgevoerd

Klaverjas/                        het Xcode-project (macOS + iOS), versie 1.1
  Klaverjas.xcodeproj
  Klaverjas/KlaverjasApp.swift
  Klaverjas/Assets.xcassets       pictogram uit de kaarten zelf

KlaverjasSwift/                   het SwiftPM-pakket
  Sources/KlaverjasKit/           de motor, met ZoekAi.swift en Toernooi.swift
  Sources/KlaverjasKaarten/       de 32 kaarten van 1990, per pixel
  Sources/KlaverjasApp/           SwiftUI: spelscherm, opties, statistiek
  Sources/{kaartenblad,pictogram,schermafdruk,spoor,toernooi,film}/  gereedschap
  Tests/                          57 proeven, waaronder het ijkspoor

Referentie/
  CSharp-engine/*.cs              de C#-motor waar ZoekAi.cs uit komt
  CSharp-scherm/                  hoe het menu en het toernooi op Windows werken
  spoor-csharp.txt                ijkspoor zaad 1
  spoor-zaad6-swift.txt           ijkspoor zaad 6 (vier gelijke kaarten)
  WIJZIGINGEN-Swift.md            wat Windows nog moet overnemen
  LEESMIJ-CSharp.md               de verantwoording van de hele omzetting
  TACTIEKEN.md                    wat elk tactieknummer betekent
  Schermafdrukken/
```

## Wat Windows nog moet overnemen

Twee dingen, allebei uitgeschreven in `Referentie/WIJZIGINGEN-Swift.md`:

1. De namen **Ednieuw** en **Ronlog** in de zichtbare teksten.
2. De grens van een miljoen spellen bij snel spelen, en 500.000 in het toernooi.

De speelwijze zelf hoeft niet: die kwam van Windows en is daar al goed.
