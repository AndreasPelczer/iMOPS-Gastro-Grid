# iMOPS Gastro-Grid — Produktreife-Status

> Letzte Aktualisierung: 2026-02-12 — Phase A–E komplett abgeschlossen (inkl. Rechtliches)
> Zweck: Ehrliche Übersicht was fertig ist, was fehlt, und in welcher Reihenfolge es angegangen wird.

---

## Legende

| Symbol | Bedeutung |
|--------|-----------|
| ✅ | Fertig und funktionsfähig |
| 🔧 | In Arbeit |
| ❌ | Fehlt komplett |
| ⚠️ | Teilweise vorhanden, Lücken |

---

## 1. Kernfunktionen

| Bereich | Status | Details |
|---------|--------|---------|
| Event-Sourcing + Journal | ✅ | Append-only, Sequence-Counter, Crash-Recovery via Replay |
| Audit-Trail (Blockchain-Hash) | ✅ | SHA256-Chain, verifyIntegrity(), HACCP-konform |
| TheBrain (RAM-Kernel) | ✅ | Thread-safe, serial Queue, get/set/kill/killTree |
| HACCP Temperatur-Erfassung | ✅ | CCP-01 Kern, CCP-02 Kühlung, KernelValidator |
| HACCP Reinigung & Desinfektion | ✅ | 4-Augen-Prinzip, SOP-Referenzen |
| Auftrags-/Einsatzverwaltung | ✅ | KernelAuftrag, KernelEinsatz, Statusmaschine |
| Rollen- und PIN-System | ✅ | Crew/Dispatcher/Director, SHA256-PIN-Hash |
| Multi-Device Sync | ✅ | SyncEngine, ConflictResolver (Last-Write-Wins) |
| Offline-first Architektur | ✅ | Komplett ohne Internet funktionsfähig |
| HACCP-Export | ✅ | Text/CSV/JSON/PDF — alle Formate mit SHA-256 Seal |

---

## 2. Onboarding & UX

| Bereich | Status | Details |
|---------|--------|---------|
| BetriebSetupView (5-Schritte-Wizard) | ✅ | Betriebsname, Branche, Produktgruppen, Bereiche, Startmodus |
| FirstRunOverlay | ✅ | Willkommen-Screen mit erster Aktion |
| SichtbarkeitManager | ✅ | Progressive Feature-Freischaltung |
| LoginView + Mitarbeiter-Erstellung | ✅ | PIN-Setup, Rollen-Auswahl |
| Guided Tour durch HACCP-Funktionen | ✅ | 6-Schritte Tour nach FirstRun, aus Settings neu startbar |
| In-App Hilfe / Tooltips | ✅ | HelpPanel mit FAQ, Schnellhilfe, Suche — erreichbar via ? Button |

---

## 3. Datenintegrität & Retention

| Bereich | Status | Details |
|---------|--------|---------|
| Journal Retention/Purge | ✅ | purgeEventsOlderThan(days: 90) — Auto-Purge beim Boot |
| AuditTrail Retention/Purge | ✅ | archiveAndPurge(olderThanDays: 365) + RETENTION_PURGE Audit-Eintrag |
| PRP-Daten Cleanup (Temperatur/Reinigung) | ✅ | purgeOldRecords(olderThanDays: 180) in beiden Stores |
| Employee-Löschung Kaskade | ✅ | delete() räumt ^ZUORDNUNG.*.{employeeID}.* mit auf |
| killTree Präzision | ✅ | Exakter Match: key == prefix ODER key.hasPrefix(prefix + ".") |
| Auto-Purge beim App-Start | ✅ | DispatchQueue.global(.utility) nach validateBootState() |
| Settings-UI Datenpflege | ✅ | Sektion mit Zählern + manueller Bereinigung |
| Schema-Versionierung | ✅ | SchemaMigrator mit Registry (Version N→N+1), Boot-Check, Audit-Logging |
| Backup/Restore (Export/Import) | ✅ | BackupManager: JSON-Vollbackup mit Checksum, Validierung, Restore in Settings |

---

## 4. Rechtliches & Compliance

| Bereich | Status | Priorität |
|---------|--------|-----------|
| Datenschutzerklärung | ✅ | [docs/DATENSCHUTZERKLAERUNG.md](docs/DATENSCHUTZERKLAERUNG.md) |
| AGB / Nutzungsbedingungen | ✅ | [docs/NUTZUNGSBEDINGUNGEN.md](docs/NUTZUNGSBEDINGUNGEN.md) |
| EULA | ✅ | [docs/EULA.md](docs/EULA.md) |
| Haftungsausschluss (EU-VO 852/2004) | ✅ | [docs/HAFTUNGSAUSSCHLUSS.md](docs/HAFTUNGSAUSSCHLUSS.md) |
| Impressum | ✅ | [docs/IMPRESSUM.md](docs/IMPRESSUM.md) |
| DSGVO-Konformität (Löschrecht etc.) | ✅ | In Datenschutzerklärung enthalten |

---

## 5. Betriebskonzept

| Bereich | Status | Details |
|---------|--------|---------|
| Notfallplan bei IT-Ausfall | ✅ | 4-Schritte-Plan, Kontakte, Wiederherstellungs-Checkliste |
| Papier-Fallback Formulare | ✅ | 4 druckfertige PDF-Formulare (Temp, Reinigung, Wareneingang, Korrektur) |
| Notfall-Modus UI | ✅ | Vereinfachte Oberflaeche mit Sofort-Aktionen, aktivierbar via Settings |
| Datenmigration bei Updates | ✅ | SchemaMigrator migriert automatisch beim Boot |
| PDF-Export für Behörden | ✅ | A4-PDF mit Temp-Protokoll, Audit-Aktionen, Integritaet, Seal |

---

## 6. Reihenfolge der Umsetzung

### Phase A: Datenintegrität — ERLEDIGT (2026-02-11)
1. ~~Journal Retention~~ — Journal.purgeEventsOlderThan(days: 90)
2. ~~AuditTrail Retention~~ — AuditTrail.archiveAndPurge(olderThanDays: 365)
3. ~~PRP-Daten Cleanup~~ — TemperatureStore/CleaningStore.purgeOldRecords(olderThanDays: 180)
4. ~~Employee-Löschung Kaskade~~ — Zuordnungen werden kaskadiert gelöscht
5. ~~killTree Präzision~~ — Konsistent mit RAMState
6. ~~Auto-Purge beim Boot~~ — Hintergrund-Queue nach validateBootState()
7. ~~Settings-UI Datenpflege~~ — Zähler + manueller Trigger

### Phase B: Rechtliches — ERLEDIGT (2026-02-12)
1. ~~AGB / Nutzungsbedingungen~~ — docs/NUTZUNGSBEDINGUNGEN.md
2. ~~Datenschutzerklärung~~ — docs/DATENSCHUTZERKLAERUNG.md
3. ~~Haftungsausschluss~~ — docs/HAFTUNGSAUSSCHLUSS.md
4. ~~EULA~~ — docs/EULA.md
5. ~~Impressum~~ — docs/IMPRESSUM.md
6. ~~DSGVO-Konformität~~ — In Datenschutzerklärung enthalten

### Phase C: Datenmigration — ERLEDIGT (2026-02-11)
1. ~~Schema-Versionierung~~ — SchemaMigrator mit Registry, Boot-Check, ^SYS.SCHEMA_VERSION
2. ~~Backup/Restore~~ — BackupManager (JSON-Vollbackup mit SHA-256 Checksum)
3. ~~Settings-UI~~ — Datensicherung-Sektion: Backup erstellen + wiederherstellen
4. ~~Boot-Integration~~ — SchemaMigrator.migrateIfNeeded() nach rebuildFromJournal()

### Phase D: Betriebskonzept — ERLEDIGT (2026-02-11)
1. ~~Notfallplan-Dokument~~ — NotfallplanView mit 4-Schritte-Sofortmassnahmen, Kontakten, Wiederherstellung
2. ~~Papier-Fallback PDF-Generator~~ — PapierFallbackGenerator: 4 Formulare (Temperatur, Reinigung, Wareneingang, Korrektur)
3. ~~PDF-Export fuer Behoerden~~ — HACCPPDFExporter: A4-PDF mit Tagesbericht, Temp-Protokoll, Audit, Integritaet

### Phase E: UX-Polish — ERLEDIGT (2026-02-11)
1. ~~Guided Tour~~ — GuidedTourOverlay: 6 Schritte (Temperatur, Reinigung, Auftraege, Audit, Export, Notfallplan)
2. ~~In-App Hilfe~~ — HelpPanelView: FAQ nach Kategorien, Schnellhilfe, Suche, Tour-Neustart
3. ~~Notfall-Modus UI~~ — NotfallModusView: Grosse Buttons, Inline-Temp-Erfassung, Papier-Export, Sofort-Backup

---

## Fazit

**Technische Basis: Solide.** Event-Sourcing, Audit-Trail, Offline-first — alles da.

**"Software fertig":** Die Kernfunktionen funktionieren. ✅

**"Unternehmenstauglich":** Retention ✅, Migrationspfad ✅, Backup/Restore ✅, Notfallplan ✅, PDF-Export ✅, Rechtliches ✅.

**"Behoerden-ready":** PDF-Export ✅, Papier-Fallback ✅, Integritaetsnachweis ✅. Pruefer bekommen alles was sie brauchen.

**"App Store ready":** Ja. Datenschutzerklärung, AGB, EULA, Haftungsausschluss und Impressum sind vorhanden. ✅

Alle Phasen (A–E) abgeschlossen. Rechtliche Dokumente aus iMOPS-Haccp übernommen.

---

## 7. Allergen-Aufroller (28.11.2026)

> Gebaut, weil ein Caterer gefragt hat. Nicht geraten: der Kern ist gegen die
> echten 850 Stammsätze gelaufen, bevor dieser Abschnitt geschrieben wurde.

### Warum es das gibt — die Rechtslage

| Vorschrift | Was sie verlangt | Folge für die App |
|---|---|---|
| § 4 Abs. 2 LMIDV | Allergene (Anhang II LMIV) auch bei **loser Ware** | gilt für Theke, Lounge, Catering |
| § 4 Abs. 3 LMIDV | schriftlich/elektronisch, vor Kaufabschluss zugänglich | Karte, Schild, Aushang oder elektronisch |
| **§ 4 Abs. 4 Nr. 2+3 LMIDV** | mündliche Auskunft nur mit **Aufzeichnung über die verwendeten Zutaten und Verarbeitungshilfsstoffe**, für Behörde und Gast unmittelbar zugänglich | **das ist diese Aufzeichnung** |
| § 5 Abs. 1 LMZDV | Zusatzstoffe als **Klartext** („mit Phosphat"), nicht als E-Nummer | Kennzahl → Wortlaut |
| § 5 Abs. 2 Nr. 2 LMZDV | gleiches Medium wie die Allergene | ein System, nicht zwei Listen |
| § 5 Abs. 3 Nr. 2 LMZDV | Klartext darf entfallen bei **vollständiger** Deklaration mit Klasse + Bezeichnung/E-Nummer plus Hinweis | der saubere Weg aus der Rezeptverwaltung |

### Was gebaut ist

| Datei | Zeilen | Inhalt |
|---|---|---|
| `Kernel/AllergenAufroller.swift` | 433 | der Kern: reine Funktion, kein SwiftUI, kein TheBrain |
| `Kernel/AllergenAufrollBruecke.swift` | 192 | Anbindung an TheBrain, Protokoll, Zuordnung bestätigen |
| `Tests/AllergenAufrollerTests.swift` | 271 | 24 Tests; der Kern zusätzlich mit 28 Prüfpunkten ausserhalb von Xcode gegengerechnet |

**Brain-Keys** (neu in `Syntax.swift` registriert):

```
^AUFROLL.{rezeptID}.ENTHAELT        "A,C,G"
^AUFROLL.{rezeptID}.ZUSATZ          "2,8"
^AUFROLL.{rezeptID}.VOLLSTAENDIG    "true" / "false"
^AUFROLL.{rezeptID}.OFFEN           Zutaten ohne Stammsatz
^AUFROLL.{rezeptID}.UNDEKLARIERT    zugeordnet, aber Allergen-Feld leer
^AUFROLL.{rezeptID}.BEFUND          der Satz für den Menschen
^AUFROLL.{rezeptID}.GERECHNET[_VON] Zeitstempel + User
^ZUTATMAP.{schluessel}              bestätigte Zuordnung Zutat → Produkt-ID
```

### Die drei Regeln, die den Unterschied machen

1. **Leer ist nicht „keine".** Ein leeres Allergen-Feld heißt „nie deklariert", nicht
   „frei von den 14". Es sperrt das Ergebnis.
2. **Ein Vorschlag ist kein Treffer.** Teiltreffer beim Namen („Butter" in „Butter zum
   Braten") sind Vorschläge und müssen von einem Menschen bestätigt werden
   (`^ZUTATMAP`). Danach wird für diesen Namen nie wieder geraten.
3. **Eine Lücke sperrt den Aushang.** `istVollstaendig` ist nur true, wenn jede Zeile
   zugeordnet **und** deklariert ist. Eine Allergenliste mit einer Lücke ist
   rechtlich wertlos — also wird sie nicht gedruckt, sondern der Befund gezeigt.

Die getippte Liste in `^ALLERGEN.REZEPT.*` wird **nie überschrieben**. Der Aufroller
rechnet daneben, und `AllergenAufroller.abgleich` zeigt die Differenz.

### 🔴 Befund aus den echten Stammdaten (850 Sätze, gemessen 28.11.2026)

| | Anzahl |
|---|---|
| mit Allergencodes deklariert | 682 |
| ausdrücklich „Keine" | 31 |
| **nie deklariert (Feld leer)** | **136** |
| **unlesbar** | **1** |
| mit Zusatzstoff-Kennzahlen | 23 |

Konkrete Fehler, die der erste Lauf gefunden hat:

- `41000 Austernsauce = "D, R"` — **R ist ein Alt-Code** aus dem 12-Code-Schema vor
  der EU-14-Migration (siehe Kopf von `Allergen.swift`). Der Code wurde migriert,
  die Saatdaten nicht. Austernsauce gehört zu N (Weichtiere).
- `90391 gekochte Eier = "G"` — G ist Milch. Eier sind C.
- `90386 Sojasauce = "K"` — K ist Sesam. Soja ist F, meist zusätzlich A (Weizen).
- Die 136 undeklarierten sind überwiegend **Salat (20), Dip (18), Dressing (13),
  Topping (8)** — also genau die zusammengesetzten Positionen, die ein Rezept haben
  müssten. Das ist das Argument für den Aufroller, kein Gegenargument.
- `Resources/Produkte.json` enthält **0 Rezept-Blöcke**. Die Zutatenkette existiert
  als Modell (`^ZUTAT.*`, `CDIngredient`, `JSONRecipe`), ist aber nicht gefüllt.

### Offen

- **Oberfläche**: `AllergenMatrixView` zeigt noch nur die getippte Liste. Sie muss
  gerechnet/getippt nebeneinander stellen und den Befundsatz tragen.
- **Rezept-Editor**: `^ZUTAT.*` kann heute niemand in der App füllen.
- **Handliste ohne Produktbezug**: `^ALLERGEN.REZEPT.{id}` benutzt eine eigene UUID,
  der Abgleich läuft deshalb über den Namen. `PRODUKT_ID` nachziehen.
- **Zusatzstoff-Kennzahlen sind Hauskonvention**, nicht Gesetz. Die Tabelle muss pro
  Betrieb einmal bestätigt werden; die Fundstelle steht je Eintrag dabei.
- **Verarbeitungshilfsstoffe** (§ 4 Abs. 4 Nr. 2 nennt sie ausdrücklich) haben noch
  kein Feld.
- **Alt-Code-Migration** der Saatdaten (R → N, und die drei Fehler oben).

---

## 8. Stufe 1 — wieder grün (28.11.2026)

Erster Build nach neun Monaten Stillstand, Xcode 27.2, ohne Anpassung:
`** TEST BUILD SUCCEEDED **` in 19 s, 0 Fehler. Danach 399 Tests, **5 Assertions rot**
in 4 Tests (`KernelBridgeTests`, `IdempotenzGateTests`). Gegengemessen mit
zurückgenommener Änderung: identisch rot, also vorbestehend.

### 🔴 Der Fehler: killTree löschte nichts

`BrainPath.task(id, "")` liefert `^TASK.{id}.` — **mit Punkt am Ende**. Seit der
Präzisierung aus Phase A (`key == prefix || key.hasPrefix(prefix + ".")`) suchte
`killTree` damit nach `^TASK.{id}..` und traf nichts.

Betroffen waren zwei Aufrufstellen von 84:

| Stelle | Folge im Betrieb |
|---|---|
| `TaskRepository.completeTask` (Zeile 87) | Abgeschlossener Auftrag wurde ins Archiv geschrieben, blieb aber in `^TASK` stehen. Die Liste der offenen Aufträge wurde nie kürzer, der Meier-Score zählte ihn weiter als offen. |
| `KernelBridge.removeJob` (Zeile 127) | Löschte gar nichts. Der Teilbaum kam beim nächsten Journal-Replay zurück. |

Also hat genau die Härtung, die das Löschen präziser machen sollte, das Löschen
abgeschaltet.

### Der Fix (`TheBrain.killTree`)

1. Punkte am Ende des Prefix werden abgeschnitten, bevor verglichen wird.
2. **Neue Sicherung:** ein Prefix, das danach nur noch `^` ist, wird verweigert und
   als `KILLTREE_DENIED` protokolliert — vorher hätte `killTree("^.")` theoretisch den
   gesamten Kernel geleert. Für das Leeren gibt es `resetAllData()`.
3. Journal und Audit tragen die **bereinigte** Wurzel, damit ein Replay genau dasselbe
   löscht wie der Originallauf.

Unkritisch, weil `completeTask` das Archiv **vor** dem Löschen schreibt: beim ersten
Start nach dem Fix verschwinden die hängengebliebenen Tasks aus `^TASK`, die
Archivkopie bleibt.

Vier neue Regressionstests in `TheBrainTests`: Punkt am Ende, mehrere Punkte,
Präzision bleibt erhalten (`^TEST.AB` löscht nicht `^TEST.ABC`), und `^` wird verweigert.

### Datenkorrekturen

Drei belegbar falsche Allergencodes in `Resources/Produkte.json` korrigiert
(`41000` Austernsauce `R`→`N`, `90391` gekochte Eier `G`→`C`, `90386` Sojasauce `K`→`F`).
Unlesbare Felder danach: **0** (vorher 1). Alles Übrige steht in
[docs/ALLERGEN-PRUEFLISTE.md](docs/ALLERGEN-PRUEFLISTE.md) und muss von einem Menschen
mit den Datenblättern abgezeichnet werden — insbesondere die **136 Positionen ohne
jede Allergen-Angabe**.

### Stand

```
403 Tests, 0 Fehler, ** TEST SUCCEEDED **
```
