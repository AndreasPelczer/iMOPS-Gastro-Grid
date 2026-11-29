# Küchen-Portal Gastro Grid (pelczer.de) — 28.11.2026

Der Küchenchef des Catering-Betriebs soll vier Fragen beantworten können, ohne sich irgendwo
anzumelden und ohne etwas zu installieren. **Muster 1:1 übernommen vom
`funk-portal`** (`~/XcodeProjects/Funk/portal/LIESMICH.md`, live seit 09.10.2026).

- `seite/` → wird nach `deadrabbit-landing/<pfad>/` kopiert (= pelczer.de, GitHub Pages,
  **öffentliches Repo**: dort nur die Seite, nie Eingaben, nie Schlüssel). `noindex`.
- `worker/` → Cloudflare-Worker `gastro-portal` + D1 `gastro-portal`: speichert die Bögen.
  Zugang nur mit Schlüssel im Header `x-schluessel`.
  - **Kundenschlüssel** (die Küche): darf **eintragen, aber nichts lesen**. Wer den Link
    weitergibt, gibt keine fremden Antworten mit heraus.
  - **Adminschlüssel** (Andreas): liest alle Bögen, setzt den Status.
  - Schlüssel nur als Worker-Secrets (`npx wrangler secret put KUNDEN_KEY` / `ADMIN_KEY`),
    nie im Repo. Lokal: `.dev.vars` (gitignored).
- Links: Küche `https://pelczer.de/<pfad>/#k=<KUNDEN_KEY>`, Andreas `…#a=<ADMIN_KEY>`.
  Die Seite zieht den Schlüssel aus dem Link und löscht ihn aus der Adresszeile.

## Der Rückweg, wenn nichts geht

Die Seite funktioniert **auch ohne Portal**. Ohne Schlüssel, bei Netzfehler oder
abgelehntem Zugang stellt sie die Antworten als Text zusammen, mit Knopf „Text
kopieren" — die Küche schickt sie per Mail oder WhatsApp. Ein Entwurf liegt zusätzlich
im Browser (`localStorage`), damit zehn Minuten Tippen nicht weg sind, wenn das
Fenster zufällt. **Das ist Absicht: das Speichern ist die Zugabe, nicht die Bedingung.**

## Stand 28.11.2026 abends — Worker LIVE, Seite noch nicht

| | |
|---|---|
| Worker | **https://gastro-portal.a-pelczer.workers.dev** (Konto a.pelczer@gmail.com) |
| D1 | `gastro-portal`, **WEUR**, `b8774ee0-05da-48bc-9cab-6908c454edd5`, Schema drin, 0 Zeilen |
| Secrets | `KUNDEN_KEY` + `ADMIN_KEY` gesetzt (je 43 Zeichen, token_urlsafe) |
| Schlüssel + fertige Links | nur in `~/.gastro-portal-schluessel` (Rechte 600) |
| `workers_dev` | true (die Seite ruft diese Adresse), `preview_urls` = false |
| Seite | in `deadrabbit-landing/kueche/index.html` **vorbereitet, NICHT gepusht** |
| Pfad | `/kueche/` (von Andreas entschieden) |

### Von außen geprüft (curl, 28.11.)

| Prüfung | Ergebnis |
|---|---|
| ohne Schlüssel | 401 |
| falscher Schlüssel | 401 |
| Kunde `/wer` | `{"rolle":"kunde"}` |
| Admin `/wer` | `{"rolle":"admin"}` |
| Kunde liest `/antworten` | **403** — die Küche sieht keine fremden Bögen |
| Kunde schickt leeren Bogen | 400 |
| Kunde schickt Bogen | `{"ok":true}`, Admin liest ihn |
| unbekannter Weg | 404 |
| CORS pelczer.de | eigener Origin zurück |
| CORS fremde Seite | bekommt `https://pelczer.de` → Browser blockt |

Der Probebogen wurde danach gelöscht, die Tabelle steht wieder bei 0.

### Was noch fehlt, damit die Küche den Link bekommt

`deadrabbit-landing` pushen (= live auf pelczer.de/kueche/). **Nur mit Andreas' Go.**
Vorher prüfen: `kueche/index.html` enthält keinen Schlüssel (geprüft: 0 Treffer) und
`noindex` steht drin.

## Offen

- **Pfad auf pelczer.de** ist noch nicht entschieden (`/kueche/`? `/gastro/`?).
- `deadrabbit-landing/gastro-grid.html` und `…-logikplan.html` sind vom **11.07.2026** und
  beschreiben Gastro Grid noch als reine HACCP-Software — von Allergenen steht dort nichts.
  Deshalb verlinkt der Fragebogen sie **nicht**; er trägt seine eigene, aktuelle Übersicht.
  Wenn die alten Seiten bleiben, gehören sie aktualisiert, bevor ein Interessent sie findet.
