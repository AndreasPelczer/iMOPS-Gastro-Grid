# HANDOFF — iMOPS Gastro Grid

**Stand: 29.11.2026, 10:35.** Letzte Arbeitssitzung: Sonntag 29.11.2026.
Diese Datei ist die Kontinuität — jede neue Instanz liest sie zuerst.

---

## 1. Wo das Produkt steht

Die App ist **seit 16.02.2026 im App Store** (v1.0, 34,99 €, id6759244283,
Bundle `io.imops.iMOPS-Gastro-Grid`). Kern ist **TheBrain**, ein
MUMPS/Globals-artiger Speicher mit Journal und Audit.

**Testlauf 29.11.2026: 519 Tests, 0 Fehler, 24 s.**
Immer mit `-parallel-testing-enabled NO` bauen (Sim-Klon-Crash bei wenig Platte).
Test-Sim: „iPhone Medimops", id `E09A51CE-B531-433F-BBBE-BB23608A064E`.

## 2. Was am 28.11. entstanden ist — und warum

Anlass: ein Caterer sucht Software für Zusatzstoffe und Rezeptverwaltung
(siehe Memory `gastro-grid-winterhalter-chance`).

**Der Befund, der den Tag bestimmt hat:** die Allergen-*Buchhaltung* war da,
die *Rechnung* fehlte. `Produkte.json` hatte **0 Rezepte** und 136 Positionen
ohne jede Allergen-Angabe. Der Stamm lag auf Gericht-Ebene, nicht auf
Zutaten-Ebene — es gab nichts, woraus man rechnen konnte.

| Datei | Zeilen | Aufgabe |
|---|---|---|
| `Kernel/AllergenAufroller.swift` | 433 | **die Rechnung**: Zutaten → Allergene + Zusatzstoffe. Rein, kein SwiftUI, kein TheBrain |
| `Kernel/AllergenAufrollBruecke.swift` | 192 | Adapter nach TheBrain (`^AUFROLL.*`, `^ZUTATMAP.*`) |
| `Kernel/RezeptStore.swift` | 197 | **der Schreibweg**, den es nie gab: Zutat anhängen/ändern/löschen |
| `Kernel/KochStammImporter.swift` | 161 | importiert 134 Zutaten + 20 Grundsaucen, idempotent |
| `Kernel/EtikettLeser.swift` | ~190 | Etikettentext → Allergen-Vorschläge. Rein, testbar ohne Kamera |
| `Kernel/EtikettScanner.swift` | 78 | Vision on-device, **ohne Netz** |
| `UI/Views/RezeptEditorView.swift` | 366 | Liste + Detail, verlinkt im Audit-Hub |
| `Resources/Allergen_Begriffe.json` | — | 243 Begriffe A–N, 29 **code-spezifische** Ausnahmen |
| `Resources/Koch_Zutaten.json` / `Koch_Grundsaucen.json` | — | aus „Der junge Hering" (eigenes Kochbuch) |

### Die drei Regeln, die nicht verhandelbar sind

1. **Leer ≠ „keine".** Ein Rezept ohne Allergenangabe ist *unbekannt*, nicht
   allergenfrei. `AllergenStand` trennt `.deklariert / .keine / .unbekannt / .unklar`.
2. **Ein Vorschlag ist kein Treffer.** Was Aufroller oder Etikettenleser findet,
   ist ein Vorschlag, den ein Mensch bestätigt (`bestaetige(...)` → `^ZUTATMAP`).
3. **Eine Lücke blockiert den Aushang.** Unvollständig = rot, nicht „fast fertig".
   Gerechnet ≠ getippt wird als **rotes Dreieck** angezeigt, nicht stillschweigend
   überschrieben.

### Nebenbei behoben

- **`killTree` löschte nichts** (Altfehler, von der Testsuite gefunden, nicht von
  mir gebaut — bewiesen durch Stash + Neulauf). Ursache: `BrainPath.task(id, "")`
  erzeugt `^TASK.{id}.`, die Präfixprüfung suchte dann `^TASK.{id}..`. Fix:
  Punkte am Ende abschneiden + Riegel gegen einen Präfix, der zu `^` zusammenfällt.
  Journal/Audit protokollieren den **gesäuberten** Pfad, sonst löscht ein Replay anders.
  Backup: `_backups/TheBrain.swift.backup_20261128_vor_killtree_fix`
- **3 falsche Allergencodes** in `Produkte.json` korrigiert (chirurgischer
  Texttausch, 3 Zeilen — nicht neu formatiert).

## 3. Das Portal (Cloudflare, läuft)

Muster abgeschaut vom funk-portal (`~/XcodeProjects/Funk/portal/`):
Worker + D1, Schlüssel im Header `x-schluessel`, zeitkonstanter Vergleich,
CORS-Allowlist, **fail-closed ohne Secrets**.

- Worker `gastro-portal` + D1 `gastro-portal` (WEUR), Tabelle `antworten`
- Worker `gastromops-weiche` → 301 auf die Fragebogen-Seite
- Seite: `portal/seite/index.html`, gespiegelt nach
  `~/XcodeProjects/deadrabbit-landing/kueche/index.html` (= pelczer.de, **öffentlich**)
- Domains: `gastromops.com` + `baumops.com` bei Cloudflare, `gastromops.de` bei Strato
- **Schlüssel liegen NUR in `~/.gastro-portal-schluessel` (chmod 600) und als
  Worker-Secret.** Nie im Repo, nie in der öffentlichen Seite.
- `portal/VORLAGE-LIEFERANTEN-MAIL.md`: Mailtext, mit dem der Küchenchef
  Datenblätter bei seinen Lieferanten anfordert (Art. 8 Abs. 2 LMIV als Grundlage).

**TOML-Falle:** `routes` muss in `wrangler.toml` **vor** `[vars]` stehen,
sonst landet es in der Tabelle und der Deploy meldet „No targets deployed".
Steht als Kommentar in der Datei.

## 4. Rechtsgrundlage (am Gesetzestext gelesen, nicht an Blogs)

- **§ 4 Abs. 2–4 LMIDV** — Allergene bei loser Ware; mündliche Auskunft nur mit
  schriftlicher/elektronischer Aufzeichnung der verwendeten Zutaten, für die
  Behörde zugänglich. **Das ist der Platz, den die Software einnimmt.**
- **§ 5 Abs. 1/2/3 LMZDV** — Zusatzstoffe als Klartext, gleiches Medium wie Allergene.
  Die Kennzahlen 1–14 sind **Hauskonvention**, kein Gesetz (`ZusatzstoffTabelle.hauskonvention`).
- **Art. 8 Abs. 2/6/7/8 LMIV** — der Lieferant *muss* die Angaben liefern.
- **Art. 21 Abs. 1 b LMIV** — Allergen muss im Zutatenverzeichnis hervorgehoben sein.

Vollständige Prüfliste mit den 136 undeklarierten Positionen: `docs/ALLERGEN-PRUEFLISTE.md`.

## 4b. Portionen hochrechnen (29.11., nach dem Aushang gebaut)

Andreas' Frage: „haben wir bei den Rezepten eine Umrechnung der Mengen pro
Person?" Gemessen: **nein.** `^PRODUKT.{id}.portionen` gab es im Kernel, in
Core Data und im JSON — aber 0 Treffer in der Oberfläche und 0 in irgendeiner
Rechnung. Ein totes Feld. Die Zutatenmengen sind Freitext.

Gebaut: **`Kernel/MengenRechner.swift`** (rein, kein SwiftUI, kein TheBrain)
+ 36 Tests in `Tests/MengenRechnerTests.swift`.

- `MengenLeser.lies(menge:einheit:)` → `.rechenbar` oder `.nichtRechenbar(grund:)`.
  Kann `100`, `0,5`, `1/2`, `1 1/2`, `1½`, `100 g`, `250g`, `ca. 200`.
- Einheiten: **g, kg, ml, l, Stück, Bund** (die, die Andreas tippt), mit
  Schreibvarianten (Stk., stck, KG, Bd.).
- 🔴 **Kiste, Karton, Sack sind EINKAUFSeinheiten, keine Rezepteinheiten.**
  Im Rezept steht kg, beim Bestellen wird daraus ein Sack. Absichtlich nicht
  erkannt. Packungsgröße am Produkt wäre ein eigenes Thema (Bestellung).
- **Die Regel — dieselbe wie beim Gedankenstrich auf dem Aushang:** was sich
  nicht sauber lesen lässt, wird NICHT hochgerechnet, sondern sichtbar als
  „nicht gerechnet" mit Grund gemeldet. Betrifft: `etwas`, `Prise`,
  `nach Geschmack`, `n.B.`, leere Menge (leer ≠ null), Spannen (`2-3`),
  fehlende Einheit, unbekannte Einheit, widersprüchliche Einheit.
- `MengenSchrift.lesbar` stuft um: 18750 g → 18,75 kg, 0,25 kg → 250 g,
  1500 ml → 1,5 l. Stück und Bund werden nie umgestuft. Schwelle liegt bei
  999,5 statt 1000, sonst stünde 999,9 g als „1000 g" da.
- `Hochrechnung.anzahlOffen` / `befundSatz` nennen die Lücke zuerst.

Oberfläche: `RezeptDetailView` hat jetzt den Abschnitt **„Portionen"**
(„Rezeptur ergibt" wird am Rezept gemerkt, „Ich brauche" nicht — das ist die
Frage von heute) und darunter die Hochrechnung Zeile für Zeile mit der alten
Menge klein darunter. `RezeptDetailView` nimmt `zielPortionen:` als Init-
Parameter, damit ein Auftrag seine Personenzahl (`AuftragChecklistItem.persons`)
durchreichen kann, ohne dass jemand sie nochmal tippt. **Noch nicht verkabelt.**

Gemessen: Bildschirmfoto im Simulator, Rahmsauce 4 → 120 Portionen.
60 g Butter → 1,8 kg, 0,5 l Milch → 15 l, ½ Bund Petersilie → 15 Bund,
„etwas" Muskat → **nicht gerechnet**, „2-3" Zwiebeln → **nicht gerechnet**.

## 5. Offen — nach Reihenfolge

1. ✅ **Scanner-Oberfläche — erledigt 29.11.** `UI/Views/EtikettScannerView.swift`
   (Audit-Hub → „Etikett lesen") + `Kernel/EtikettBeleg.swift`. Zutat wählen,
   Foto (Kamera oder Mediathek), Vorschlag ankreuzen, mit Beleg speichern.
   Neue Schlüssel `^ETIKETT.{produktID}.{belegID}.*` mit Rohtext, Datum, Name,
   VORHER/NACHHER und dem Foto in `Documents/Etiketten/`.
   **Nichts fällt still weg:** was aus dem Stamm verschwinden würde, steht rot
   vor dem Speichern. Leere Bestätigung schreibt „Keine" (= Aussage), nicht ""
   (= unbekannt). Kamera-Wrapper wiederverwendet (`RCACameraView`,
   `RCAPhotoPicker` aus `RCAHubView`), nicht neu gebaut.
   Kette einmal ganz gemessen: gezeichnetes Etikett → Vision → WEIZENMEHL→A,
   MAGERMILCHPULVER→G, SELLERIE→I (alle hervorgehoben) → Beleg → Stamm `A,G,I`.
   🔴 **Was noch fehlt:** der Finger-Durchlauf auf echtem Gerät mit echter Dose.
   Im Simulator lässt sich nicht tippen, die Kette ist über Code gemessen.
2. ✅ **Allergen-Aushang — gebaut 29.11.** `Kernel/AushangBlatt.swift` (rein:
   entscheidet, OB ein Blatt entsteht und WAS daraufsteht), `Export/AushangPDFExporter.swift`
   (A4, nach dem Muster von `HACCPPDFExporter`), `UI/Views/AushangView.swift`
   (Rezept-Editor → „Aushang erstellen"). Dazu die Prüf-Unterschrift
   `^AUFROLL.{id}.GEPRUEFT_VON / _AM / _STAND`.
   Was dabei durchgesetzt ist, jedes mit Test:
   - Lücke im Ergebnis → **kein Blatt**, auch keins zur Ansicht, nur der Befundsatz.
   - Ohne Abzeichnung und ohne Betrieb (Art. 8 LMIV) → kein Blatt.
   - **Abzeichnen geht nur bei lückenlosem Ergebnis**, und die Unterschrift trägt
     einen Fingerabdruck des Ergebnisses: kommt später eine Zutat dazu, wird sie
     als hinfällig angezeigt statt stillschweigend weiterzugelten.
   - Anhang II im vollen Wortlaut; bei **A und H die konkrete Art** (Weizen,
     Haselnuss …), gelesen aus den Zutatennamen. Ist sie nicht erkennbar, wird
     **gesperrt statt verallgemeinert**.
   - Kennzahl 5 „geschwefelt" bringt **Allergen L** mit, auch wenn die
     Zutatenrechnung es nicht hatte.
   🔴 Offen: das Feld „Verarbeitungshilfsstoff + Allergen-Herkunft" am Stammsatz
   (§ 4 Abs. 4 Nr. 2) — Datenmodell-Änderung mit Import-Folgen, eigener Punkt.
   ✅ **Menü-Matrix ebenfalls gebaut (29.11.):** `Kernel/AushangMatrix.swift`,
   `Export/AushangMatrixPDFExporter.swift` (A4 quer),
   `UI/Views/AushangMatrixView.swift` (Rezepte → Werkzeugleiste „Menü-Matrix").
   Sie ist eine **Ansicht**, keine zweite Wahrheit: gebaut aus denselben
   lückenlosen, abgezeichneten Ergebnissen wie das Einzelblatt.
   🔴 Die wichtigste Regel dort: **ein Gedankenstrich darf nie „nie geprüft"
   heißen.** Ein Gericht ohne freigegebenes Ergebnis bekommt keine Zeile aus
   Strichen, sondern steht als „in Prüfung" quer über die Spalten. Die
   Zusatzstoff-Legende wird aus `ZusatzstoffTabelle` gedruckt, nie getippt, und
   enthält nur die Kennzahlen, die auf dem Blatt wirklich vorkommen — sonst sagt
   die Legende irgendwann etwas anderes als die Rechnung.
   Die offene Frage an die Küche bleibt: hängt am Gericht das Einzelblatt, oder reicht die
   Matrix als Gast-Überblick? Beides ist jetzt da, er muss nur noch wählen.

3. **Zusatzstoff-Wortlaut korrigiert (29.11.)** — die Klartexte nach § 5 LMZDV
   standen mit „oe/ae/ue" im Code und wären so auf dem Gästeblatt gelandet
   („mit Nitritpoekelsalz"). Jetzt mit Umlaut, ebenso der Befundsatz
   („UNVOLLSTÄNDIG") und „bestätigte Zuordnung".
4. **Gemini aus dem Allergenpfad werfen.** `ChefIQ/GeminiClinicalService.swift`
   (58 Zeilen), eine Aufrufstelle `IntelligenceHub.swift:30`, SPM-Paket
   `generative-ai-swift`. Der Allergenpfad läuft schon ohne. ~2–3 h.
5. ~~**`allergene_geprueft_von` / `_am`**~~ → erledigt mit dem Aushang (s. o.). Offen bleibt das Feld — wer hat wann geprüft.
   Ohne das ist die Aufzeichnung nach LMIDV ohne Unterschrift.
6. **Aufroller nach `kernel-core` (Rust) portieren**, mit *gemeinsamer*
   Fixture-Datei, damit Swift und Rust nie unterschiedlich rechnen können.
   Die WASM-Tür steht schon (`crates/kernel-wasm`). Das ist der Weg zu Windows/Web.
7. **Core-Data → Kernel-Migration** (Paket 1) fertigstellen.
8. ~~**Namensrecht:**~~ geklärt 29.11. — „Gastromops" ist in DPMA und EUIPO frei (0 Treffer über TMview), „GastroGrid" kollidiert mit einer aktiven Düsseldorfer Plattform (§ 5 MarkenG). Alt: DPMA/EUIPO auf eine Wortmarke „GastroGrid" prüfen — es gibt
   eine aktive Düsseldorfer Firma gleichen Namens. Deshalb die Marke **Gastromops**.
9. `gastromops.de` war bei DENIC noch `free` → wenn sie da ist, an die Weiche
   hängen und die Nameserver zu Cloudflare umziehen.

## 6. Fallen, die Zeit gekostet haben

- **Nicht `OCRService` für Etiketten wiederverwenden.** Der setzt
  `usesLanguageCorrection = true` — richtig für Fließtext, falsch für ein
  Zutatenverzeichnis („Hühnereiweiß" wird sonst zu etwas Lesbarem korrigiert).
  `EtikettScanner` setzt bewusst `false` + `["de-DE","en-US"]`.
- **Ausnahmen im Begriffsregister müssen code-spezifisch sein.** Pauschal
  „sojamilch" ausschließen unterdrückt **F** (Soja) gleich mit. Jede Ausnahme
  nennt die Codes, für die sie gilt.
- **Nie eine große JSON neu formatieren.** Ein `indent=2` auf `Produkte.json`
  erzeugte 16.165 Diff-Zeilen. Zurückgeholt vom Backup, chirurgisch ersetzt.
- **Zutat-Indizes nach dem Löschen nicht wiederverwenden** — Journal-Schlüssel
  dürfen nicht umgeschrieben werden.
- **Open Food Facts geht**, entgegen meiner ersten Behauptung: Produkt per
  Barcode = HTTP 200 mit Allergenen, Zusatzstoffen und deutschen Zutatenlisten.
  Nur die *Such*-Endpunkte laufen in einen Timeout.

## 7. 🔴 Dieses Repo ist ÖFFENTLICH

`AndreasPelczer/iMOPS-Gastro-Grid`, Sichtbarkeit **PUBLIC** (gemessen 29.11.).
Daraus folgt eine harte Regel:

**Kein Papier über einen namentlich genannten Interessenten, keine Verkaufs-
strategie, keine Namen von Ansprechpartnern in dieses Repo.** Technik ja,
Rechtslage ja, Zahlen aus den eigenen Daten ja — aber nichts, was jemandem
schadet, der es über sich selbst liest.

**Entschieden am 29.11.:** die Planungspapiere liegen im Obsidian-Vault unter
`~/Alles-Vault/1_Mopsiversum-MEISTER/50-Business/Gastro-Winterhalter/`
(Plan, Aushang-Spezifikation, Demo-Drehbuch, Markenrecherche). Der Vault ist
kein Git-Repo und synchronisiert nirgendwohin. Dort wird auch weiter
geschrieben — nicht in `docs/`.

Am selben Tag aus der lokalen Historie entfernt (vor dem Push): der Name des
Ansprechpartners samt Arbeitgeber und Funktion in `portal/LIESMICH.md` und
`portal/VORLAGE-LIEFERANTEN-MAIL.md`. Stehen geblieben ist die persönliche
Anrede auf `portal/seite/index.html` — das ist die für ihn gemachte Seite,
`noindex`, und ohne Anrede wäre sie ein Formular statt einer Einladung.

Arbeitsteilung: Chattie schreibt die Papiere, ich den Code. Mir gehört diese
Datei; wer etwas fertig hat, meldet den Zustand, der andere trägt ihn nach.
