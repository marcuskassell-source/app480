# 480 – iPhone-app (SwiftUI)

Planera föräldradagarna tillsammans. iOS 17+, SwiftUI, Swift Charts, WidgetKit och Vision.

## Kom igång (5 min)

1. Packa upp och öppna `App480.xcodeproj` i Xcode 16 eller senare.
2. Välj projektet → targeten **App480** → *Signing & Capabilities* → välj ditt **Team**.
   Gör samma sak för targeten **Widget480Extension**.
3. Byt gärna bundle-id `se.kassell.app480` (och `.widget`) till något eget om det krockar.
4. Kör på simulator eller din iPhone (⌘R). På en riktig iPhone: godkänn utvecklaren under
   *Inställningar → Allmänt → VPN och enhetshantering* första gången.

### App Group (för widgeten)
Appen och widgeten delar data via App Group `group.se.kassell.app480`.
Ändrar du bundle-id: byt gruppnamnet på tre ställen – `Config/App480.entitlements`,
`Config/Widget480.entitlements` och `Shared/SharedStorage.swift`.
Med ett gratis Apple-ID kan App Groups ibland nekas. Då fungerar appen ändå, men widgeten
visar exempeldata. Med betalt utvecklarkonto (99 USD/år) fungerar allt, och det krävs för App Store/TestFlight.

### iCloud (konto och säkerhetskopia)
Planen sparas lokalt och synkas till användarens eget Apple-ID via iCloud Key-Value Store
(`App480/CloudSync.swift`). Den följer med till ny telefon och kan hämtas igen vid ominstallation.
Kräver betalt utvecklarkonto, eftersom iCloud-rättigheten inte finns för gratis-Apple-ID. Delning med
partner på ett annat Apple-ID kräver CloudKit-delning och finns inte än.

## Struktur

| Mapp | Innehåll |
|---|---|
| `Shared/` | Modeller, regelmotor, beräkningar, lagring och färger. Används av både app och widget |
| `App480/` | Appens skärmar: Översikt, Plan, Ekonomi, Importera, Inställningar, introduktion |
| `Widget480/` | Widgets för hemskärm (liten/medel) och låsskärm (cirkel/rektangel) |
| `Config/` | Entitlements och widgetens Info.plist |

## Vad som räknas

- 480 dagar: 240 per förälder (195 sjukpenningnivå + 45 lägstanivå), 90 reserverade var.
- Överlåtelse av dagar (max 150 per förälder).
- Dubbeldagar: max 60, före 15 månader.
- 4-årsregeln: högst 96 dagar får sparas efter 4-årsdagen.
- 12-årsgräns.
- Ersättning: SGI (tak 10 prisbasbelopp) × 0,97 × 0,8 / 365, lägstanivå 180 kr/dag.
  Belopp för 2026 ligger i `Shared/Rules.swift` – kontrollera mot Försäkringskassan varje år.
- Ekonomi: ungefärlig nettoinkomst per månad med lön, föräldrapenning, föräldralön och en enkel skattesats.

"Uttagna" dagar = senaste importen från FK + perioder efter importdatum fram till idag.
Utan import räknas alla perioder bakåt i tiden som uttagna.

## Import från FK
Skärmbilden läses med Apples Vision direkt på telefonen. Tolkningen (`FKParser` i
`App480/ScreenshotReader.swift`) letar efter orden "sjukpenning", "lägsta" och "dubbel" och
tar närmaste siffra. FK:s layout kan ändras, så användaren bekräftar alltid värdena. Testa med
en riktig skärmbild och justera nyckelorden vid behov.

## Inte med ännu
- Synk mellan två telefoner (iCloud/CloudKit) – idag delas en sammanfattning via Dela-knappen.
- Mörkt läge (appen är låst till ljust).
- Exakt skatteberäkning per kommun.
