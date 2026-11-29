-- Kuechen-Portal Gastro Grid: die Antworten auf die vier Fragen.
-- Eine Zeile je abgeschickter Bogen. Kein Kundendatenbestand, nur Auskuenfte.
CREATE TABLE IF NOT EXISTS antworten (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  zeit TEXT NOT NULL DEFAULT (datetime('now')),
  von TEXT NOT NULL,                  -- 'kunde' oder 'admin'
  wer TEXT NOT NULL DEFAULT '',       -- selbst angegebener Name
  betrieb TEXT NOT NULL DEFAULT '',   -- welcher Betrieb geantwortet hat
  bogen TEXT NOT NULL DEFAULT '{}',   -- JSON: f1..f4 + Freitexte
  status TEXT NOT NULL DEFAULT 'neu'  -- neu | gelesen | erledigt
);
CREATE INDEX IF NOT EXISTS ix_zeit ON antworten(zeit);
