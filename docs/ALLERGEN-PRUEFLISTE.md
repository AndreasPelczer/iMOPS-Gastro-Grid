# Allergen-Prüfliste — muss abgezeichnet werden

> Erstellt 28.11.2026 beim Bau des Rezept-Allergen-Aufrollers.
> **Diese Liste ist keine Deklaration.** Sie ist die Liste der Stellen, an denen
> eine Deklaration fehlt oder zweifelhaft ist. Abzeichnen darf nur, wer die
> Datenblätter vor sich hat.

## 1. Korrigiert — belegbar falsche Codes (3)

| ID | Produkt | war | ist | Beleg |
|---|---|---|---|---|
| `41000` | Austernsauce | `D, R` | `D, N` | `R` ist kein EU-14-Code, sondern aus dem alten 12-Code-Schema (siehe Kopf von `Allergen.swift`). Die eigene Beschreibung des Satzes nennt „Austernextrakt" → **N** (Weichtiere). `D` (Fisch) bleibt unangetastet. |
| `90391` | gekochte Eier | `G` | `C` | `G` ist Milch/Laktose. Gekochte Eier sind **C** (Ei). |
| `90386` | Sojasauce | `K` | `F` | `K` ist Sesam — dafür gibt es in diesem Satz keinen Anhaltspunkt. Sojasauce enthält Soja → **F**. |

Sicherung: `_backups/Produkte.json.backup_20261128_vor_allergenfix`.

## 2. 🔴 Offen — zu prüfen, BEVOR daraus ein Aushang wird

Hier ist mit Absicht **nichts** eingetragen worden. Ein geratener Code ist
schlimmer als eine erkennbare Lücke: die Lücke sperrt den Aufroller, der falsche
Code druckt still ein falsches Etikett.

- [ ] **`90386` Sojasauce — fehlt `A` (Gluten)?** Gebraute Sojasauce enthält in der
      Regel Weizen, Tamari nicht. Ans Datenblatt der tatsächlich eingekauften Sauce.
- [ ] **`41000` Austernsauce — fehlen `A` und/oder `F`?** Austernsaucen haben meist
      eine Soja-/Weizenbasis. Ans Datenblatt.
- [ ] **Alt-Code-Durchsuchung abgeschlossen?** `R` war der einzige Treffer im
      aktuellen Bestand (gemessen: 0 unlesbare Felder nach der Korrektur). Bei jedem
      künftigen Import erneut prüfen — das alte Schema kannte auch `P`.

## 3. 🔴 136 Positionen ohne jede Allergen-Angabe

Ein leeres Feld heißt im Aufroller **„nie deklariert"**, nicht „frei von den 14".
Jedes Rezept, das eine dieser Positionen verwendet, bleibt deshalb unvollständig
und wird nicht als Aushang freigegeben. Das ist gewollt.

Auffällig: die Häufung bei **Salat, Dip, Dressing, Topping** — also bei
zusammengesetzten Positionen, die eigentlich ein Rezept haben müssten. Für die ist
der Aufroller die Lösung, nicht die Handeingabe: Zutaten hinterlegen, dann rechnet
er die Codes selbst.

### Salat (20)

- [ ] `90122` Apfel Lauchsalat (vegan)
- [ ] `90127` Babyleaf Salat mit Tomate und Kürbiskernen
- [ ] `90126` Bagel Sieben-Kräuterfrischkäse
- [ ] `90103` Blattsalat-Variation
- [ ] `90147` Chicoree Salat
- [ ] `90148` Chinakohl Karottensalat
- [ ] `90154` Erbsensalat
- [ ] `90166` Gemüsesalat aus der Provence in feurigem Tomatensugo
- [ ] `90170` Graupensalat (Erbse, Minze, rote Zwiebeln)
- [ ] `90271` Halbe belegte Brötchen_ Allgäuer Bergkäse
- [ ] `90214` Paprika Zucchini Salat mit Chili Sauce mariniert
- [ ] `90226` Romanaherzen mit Süßkartoffeln
- [ ] `90230` Römersalat mit Schinkenstreifen und Ei
- [ ] `90249` Salat von Edelpilzen in Sherry mit Vinaigrette
- [ ] `90227` Salat von Süßkartoffeln, Bohnen und Granatapfel
- [ ] `90260` Shakarkanad_Süßkartoffel,Koriander
- [ ] `90258` Süßkartoffeln, Rosenkohl, Pastinake
- [ ] `90268` Tomaten Granatapfel- Salat
- [ ] `90155` Wildkräutersalat
- [ ] `90252` Zitronengrasschaum.grünen Spargel_schwarzer Sesam

### Dip (18)

- [ ] `90308` , verfeinert mit Crema Balsamico
- [ ] `90310` Bagel Putenbrust, Lollo Bionda, Tomate und Salatgurke
- [ ] `90309` Bagel_Veganer Käse
- [ ] `90278` Chutney Green Chili _ Indische Art
- [ ] `90277` Chutney Hot Mango _ Indische Art
- [ ] `90297` Cookies_Schokolade
- [ ] `90280` Cream Cheese
- [ ] `90296` Feigensenf
- [ ] `90298` Gurken Tomaten Raita _ Indische Art
- [ ] `90281` Knabbergebäck alle Sorten
- [ ] `90301` Königsberger Klopse mit Kapern-Sauce
- [ ] `90303` Mojo verde
- [ ] `90311` Salsa Chili_ alle Sorten
- [ ] `90314` Senfsahne
- [ ] `90317` SweetChili Sauce
- [ ] `90319` Tomaten Oliven Dip
- [ ] `90318` Tomaten Salsa
- [ ] `90321` Zwiebelconfit

### Dressing (13)

- [ ] `90360` Apfeldressing
- [ ] `90362` Avocado Kokosmilch Dresssing
- [ ] `90375` Basilikumcreme mit Erdbeeren
- [ ] `90374` Brotstulle Rote Bete Schafskäsecreme
- [ ] `90367` Hähnchenschnitzel /
- [ ] `90377` Limetten Dressing
- [ ] `90379` Limetten Minz Dressing
- [ ] `90381` Preiselbeer Dressing
- [ ] `90385` Senf-Thymiandressing
- [ ] `90387` Thaicurry Mango Sauce
- [ ] `90388` Tomaten Rosmarin Dressing
- [ ] `90389` Tomatenvinaigrette
- [ ] `90390` Zitusfruchtdressing (glutenfrei/vegan)

### Topping (8)

- [ ] `90394` Bacon
- [ ] `90402` Boeuf Boeurguignon mit
- [ ] `90405` Peperoni
- [ ] `90406` Preiselbeeren
- [ ] `90407` Rindfleisch à part
- [ ] `90411` Topping Kerne
- [ ] `90410` Topping _ Microgreens
- [ ] `90414` mediterrane Oliven

### Fingerfood (7)

- [ ] `90002` Antipasti in Rosmarinöl gebraten
- [ ] `90604` Backpflaume im Speckmantel
- [ ] `90033` Datteln im Speckmantel
- [ ] `90630` Flammküchle Elsässer Art
- [ ] `91531` Schöne Bescherung (Haselnusscreme)
- [ ] `90427` Zweierlei pikante Mini Muffins
- [ ] `91541` Zweierlei von der Kirsche mit Knallbrause

### poultry (6)

- [ ] `32060` 1/2 Grillente entbeint
- [ ] `24104` Hähnchenbrust Marengo
- [ ] `28085` Hähnchengyros (gegart)
- [ ] `10082` Hähnchenroulade Marengo (roh)
- [ ] `10106` Hähnchenroulade Mexiko (pikant)
- [ ] `11025` Perlhuhnbrust Steinpilzfüllung

### Salatbüffet (6)

- [ ] `90348` Gekochter Schinken
- [ ] `90356` Neu
- [ ] `90341` Salatplatte / Frische bunte Marktsalate
- [ ] `90346` Topping (Tomaten, Gurken, Paprika, Karotten….etc)
- [ ] `90359` Zitronenecken
- [ ] `90355` von Schär

### Beilage (4)

- [ ] `91881` Pommes Frites
- [ ] `90065` Rosmarinkartoffeln
- [ ] `90055` Speckbohnenbündchen
- [ ] `90053` Wildreismischung

### Foccacia (4)

- [ ] `90563` Foccacia mit medi. Frischkäse
- [ ] `90565` Foccacia, Salami, getr. Tomate
- [ ] `90566` Foccacia, Serrano
- [ ] `90551` Tomate-Mozzarella-Rucola

### Kuchen (4)

- [ ] `91639` Orangen-Schokoladen-Cheesecake
- [ ] `91550` Rhabarber-Erdbeer Schnitte
- [ ] `91842` Veganer Zitronen-Nuss-Kuchen
- [ ] `91785` Zwetschgenkuchen

### Gebäck (4)

- [ ] `91804` Baklava
- [ ] `91595` Kaffeegebäck
- [ ] `91812` Marillenknödel
- [ ] `91607` Mini Cheesecake

### meat (3)

- [ ] `41498` Hirschpflanzerl
- [ ] `17157` Hirschrückensteak Waldpilze
- [ ] `15007` Saltimbocca vom Kalb (roh)

### Dessert (3)

- [ ] `90058` "Obstsalat ""Exotic"""
- [ ] `90100` Obstspieße der Saison
- [ ] `90023` Rhabarberkompott mit Erdbeeren

### Gericht (3)

- [ ] `90420` Gartengemüsesticks
- [ ] `90425` Mini-Weizen-Dipstick
- [ ] `90418` Tortellini Ricotta Spinat

### Gemüse (2)

- [ ] `91278` Kohlrouladen
- [ ] `10051` mehligen Kartoffeln

### veggie (2)

- [ ] `19065` Rote Beete Patty
- [ ] `41137` Tomaten-Oliventatar auf Guacamole

### Vorspeise (2)

- [ ] `90070` Gefüllte Weinblätter (Dolmades)
- [ ] `90035` Melone mit Parmaschinken

### Frühstück (2)

- [ ] `90339` Coppa di Parma _ Ohne Allergene
- [ ] `90335` Schinkenvaration

### Chutney (2)

- [ ] `90544` Chutney Apfel
- [ ] `90549` Chutney Mango

### Sandwich (2)

- [ ] `90582` Sandwich Käse
- [ ] `90584` Sandwich Putenbrust

### Suppe (2)

- [ ] `90649` Apfel- Currysuppe
- [ ] `90681` Kürbis-Kokos-Limettensuppe

### Fertigprodukte (2)

- [ ] `91549` Flammküchle Apfel-Zimt
- [ ] `91145` Mini Pizza Salami

### Eis (2)

- [ ] `91673` Erdbeersorbet_ VEGAN
- [ ] `91612` Himbeereis

### appetizer (1)

- [ ] `41090` Delice von Entenbrust

### Allgemein (1)

- [ ] `90174` Herbst

### Brötchen (1)

- [ ] `90457` Harissa und Sesam - Creme

### Brot (1)

- [ ] `90527` Pitabrot

### Aufstrich (1)

- [ ] `90529` Currycreme

### Croissant (1)

- [ ] `90558` Mini-Croissant mit Frischkäse

### Fleisch (1)

- [ ] `90872` Saltimbocca v. Kalb

### Beilagen (1)

- [ ] `91023` Brezen-Serviettenknödel

### Mousse (1)

- [ ] `91603` Vollmilchmousse mit Passionsfruchtkern

### Joghurt (1)

- [ ] `91645` Erdbeer- Joghurt mit Schokostreusel

### Kompott (1)

- [ ] `91648` Rote Grütze

### Pausen (1)

- [ ] `91667` Laugenbrezel Laktosefrei + Glutenfrei

### Getränk (1)

- [ ] `91719` Mango Lassi _ Indische Art

### Hauptspeise (1)

- [ ] `91816` """Kalbstafelspitz """"Frankfurt"""" grüne Soße"""

### Sauce (1)

- [ ] `91880` Mango Chili Dressing

## 4. Empfehlung zur Struktur

Den Stammsätzen fehlt ein Feld, das es in jedem HACCP-Dokument gibt:
**wer hat es geprüft und wann.** Ohne das ist nicht unterscheidbar zwischen
„von einem Koch am Datenblatt geprüft" und „irgendwann mal eingetippt".

Vorschlag: `allergene_geprueft_von` + `allergene_geprueft_am` am Produkt, und der
Aufroller behandelt einen ungeprüften Satz wie eine Lücke, sobald das Feld existiert.
Damit wird aus der Deklaration ein Nachweis — und genau den verlangt
§ 4 Abs. 4 Nr. 2 LMIDV.
