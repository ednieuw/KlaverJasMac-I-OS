# Schermafdrukken voor de App Store

Gemaakt met het gereedschap in het pakket, dus opnieuw te maken zodra er iets
aan het scherm verandert:

    cd KlaverjasSwift
    swift build -c release
    .build/release/schermafdruk <pad> <zetten> <breedte> <hoogte> <wat> <taal> <schaal> <aanraak>

`wat` is `spel`, `troef`, `einde`, `stat`, `opties` of `samen`; `zetten`
bepaalt hoe ver het spel gevorderd is voordat de afdruk gemaakt wordt.

**`breedte`/`hoogte` zijn puntmaten, geen pixelmaten** — de tabel hieronder
noemt per apparaat allebei; gebruik de puntmaat (bijv. 428 x 926 voor
iPhone 6,5"), niet de uiteindelijke pixelmaat (1284 x 2778). `schaal`
vermenigvuldigt dat zelf naar de pixelmaat die de App Store wil; punt- én
pixelmaat er allebei induwen geeft een plaatje dat `schaal` keer te groot is
én de verkeerde (brede) indeling toont, omdat het scherm zichzelf dan voor
een breed toestel aanziet. `aanraak` is `mac` voor de brede indeling, of
`telefoon`/`tablet` voor de smalle — weglaten gebruikt de indeling van het
apparaat waar dit commando zelf op draait, wat op een Mac dus altijd `mac`
oplevert, ook voor een iPhone- of iPad-afdruk.

**Val op met `en`:** `SpelModel()` leest bij het opstarten de echt opgeslagen
taalvoorkeur van dít apparaat en zet `Taal.engels` daarmee terug, ná het
moment dat de speltekst al vastligt maar vóór schermen als `samen`/`opties`/
`stat`/`regels` getekend worden — die lezen hun tekst namelijk pas live bij
het tekenen. Op een apparaat waar de taal ooit op Nederlands is gezet (zoals
deze Mac, na genoeg keer de echte app te hebben gebruikt) leverde `... en`
voor die schermen dus alsnog een Nederlandse afdruk op, ondanks de vlag. Sinds
15 september 2026 zet `Schermafdruk.swift` de gekozen taal ná die reset
opnieuw goed (via `model.engels`, niet via `Taal.engels` terugvragen) — dit
is dus al gerepareerd, niet iets om zelf nog bij te houden.

## Wat er in staat

| bestand | wat je ziet |
|---|---|
| 1-spelen.png | midden in een slag, jouw hand onderin |
| 2-troef.png | de troefvraag |
| 3-uitslag.png | het eind van een spel, met de stand |
| 4-statistiek.png | de tellingen en de tactieken |
| 5-opties.png | het optieblad |
| 6-samenspelen.png | het verbindscherm: openstellen of zoeken, bij het begin van "Samen spelen" |

## Maten

| map | maat | waarvoor |
|---|---|---|
| iphone-6.5-nl, iphone-6.5-en | 1284 x 2778 | iPhone 6,5 duim (428 x 926 punten, schaal 3) |
| iphone-6.9-nl, iphone-6.9-en | 1320 x 2868 | iPhone 6,9 duim (440 x 956 punten, schaal 3) |
| ipad-nl, ipad-en | 2064 x 2752 | iPad 13 duim staand (1032 x 1376 punten, schaal 2) |
| mac-nl, mac-en | 2880 x 1800 | Mac (1440 x 900 punten, schaal 2) |
| mac-voorvertoning | 1920 x 1080 | voorvertoningsfilm voor de Mac |

App Store Connect vraagt per maatvak om een eigen reeks. Welk vak je krijgt
hangt af van de toestellen die je aanvinkt; staat er 1242 x 2688 of
1284 x 2778 bij, dan is dat het vak van 6,5 duim en gebruik je de map
`iphone-6.5-*`. Staat er 1320 x 2868, dan is het 6,9 duim.

Alle maten hier zijn maten die App Store Connect aanneemt. Binnen één map
zijn alle afdrukken even groot; dat is een eis.

## Bij het inleveren

De Nederlandse afdrukken horen bij de Nederlandse app-omschrijving, de Engelse
bij de Engelse. Zet in App Store Connect eerst de talen klaar en laad daarna per
taal de bijbehorende map.


## De voorvertoning voor de Mac

`mac-voorvertoning/klaverjas-demo-nl.mp4` en `-en.mp4` laten de computer beide
kanten spelen: één spel van acht slagen, met de melding boven in beeld en de
stand rechts.

* 1920 x 1080, 30 beelden per seconde, H.264 — wat App Store Connect voor een
  Mac-voorvertoning aanneemt
* 22,9 seconden, binnen de vereiste 15 tot 30
* ruim 4 MB

De beelden komen uit het spel zelf: dezelfde View, dezelfde kaarten. Er is
niets nagebouwd en niets van een scherm gefilmd.

Opnieuw maken:

```bash
cd KlaverjasSwift
swift run -c release film ../appstore/mac-voorvertoning/klaverjas-demo-nl.mp4 1920 1080 nl 0.55
```

Het laatste getal is hoe lang elke zet in beeld blijft. Groter maakt de film
rustiger en langer; boven de 30 seconden neemt de App Store hem niet meer aan.
