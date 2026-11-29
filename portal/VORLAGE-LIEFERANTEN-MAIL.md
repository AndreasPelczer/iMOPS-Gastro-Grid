# Vorlage: Allergene und Zusatzstoffe beim Lieferanten anfordern

Für die Küche (oder jede andere). Steht auch auf `pelczer.de/kueche/` unter
Frage 2 zum Kopieren — diese Datei ist die Fassung zum Weiterleiten.

## Warum der Lieferant liefern muss

Nicht Bitte, sondern Pflicht. VO (EU) Nr. 1169/2011 (LMIV), Artikel 8:

| Absatz | Wortlaut (gekürzt) | Für wen |
|---|---|---|
| **Abs. 2** | der Verantwortliche „gewährleistet … das Vorhandensein und die Richtigkeit der Informationen" | **die Küche** — deshalb braucht sie die Angaben |
| **Abs. 6** | bei **nicht vorverpackter** Ware für Endverbraucher/Gemeinschaftsverpflegung: die Information muss „an den Lebensmittelunternehmer übermittelt werden, der die Lebensmittel erhält" | der Lieferant |
| **Abs. 7** | bei **vorverpackter** Ware: Pflichtangaben auf Verpackung, Etikett **oder auf den Handelspapieren**, die beiliegen oder vorher geschickt wurden | der Lieferant |
| **Abs. 8** | wer an andere Lebensmittelunternehmer liefert, stellt sicher, „dass diese … **ausreichende Informationen erhalten**, um ihre Verpflichtungen nach Absatz 2 erfüllen zu können" | der Lieferant |

Wortlaut geprüft am 28.11.2026.

## Der entscheidende Unterschied

„Schicken Sie mir die Datenblätter" → **dreihundert PDFs**, die jemand abtippt.
„Schicken Sie mir eine Datei mit den Artikeln, die wir beziehen" → **eine Tabelle**,
die man importiert. Das sind Wochen Unterschied, nicht Stunden.

Adressat ist der **Außendienstler / Kundenbetreuer** mit Kundennummer, nicht die
allgemeine info@-Adresse.

## Der Text

```
Betreff: Allergene und Zusatzstoffe zu unserem Artikelstamm — Kundennummer [eintragen]

Sehr geehrte Damen und Herren,

wir stellen unsere Allergen- und Zusatzstoffdokumentation auf ein System um und
benötigen dafür Ihre Produktangaben in verarbeitbarer Form.

Bitte senden Sie uns eine Datei (Excel oder CSV) mit allen Artikeln, die wir bei
Ihnen beziehen, und je Artikel:

  - Artikelnummer und Bezeichnung
  - Gebindegröße
  - die 14 Allergene nach Anhang II der VO (EU) Nr. 1169/2011
  - die kennzeichnungspflichtigen Zusatzstoffe
  - das Zutatenverzeichnis

Einzelne PDF-Datenblätter helfen uns nicht weiter — wir benötigen den Artikelstamm
in einer Datei.

Bitte nennen Sie uns außerdem den Stand der Angaben und auf welchem Weg Sie uns
über Rezepturänderungen informieren.

Rechtsgrundlage ist Artikel 8 Absatz 6 bis 8 der Verordnung (EU) Nr. 1169/2011.

Falls Sie ein Kundenportal mit Spezifikationsexport anbieten, genügt uns auch ein
Zugang dorthin.

Vielen Dank und freundliche Grüße
```

## Zwei Dinge, die dazugehören

**Der Stand ist Teil der Angabe.** Rezepturen ändern sich — ein Lieferant stellt von
Sonnenblumen- auf Rapsöl um, und ein Allergen kommt dazu oder fällt weg. Ein
Datenblatt von 2023 ist vor einem Kontrolleur keine Verteidigung. Deshalb steht die
Frage nach dem Änderungsweg mit in der Mail, und deshalb braucht der Stammsatz im
System ein `allergene_geprueft_von` + `allergene_geprueft_am`
(siehe [docs/ALLERGEN-PRUEFLISTE.md](../docs/ALLERGEN-PRUEFLISTE.md), Abschnitt 4).

**Erst im Portal nachsehen.** Große Großhändler pflegen Spezifikationen in ihren
Kundenportalen, oft mit Export. Dann ist die Datei in zehn Minuten da, statt in zwei
Wochen per Mail. Deswegen der letzte Absatz im Text.
