# iMOPS Gastro Grid

**Deterministische Produktions- und HACCP-Software für Menschen unter Druck.**

iMOPS Gastro Grid ist eine native iOS- und macOS-App für professionelle Küchen,
Betriebe mit hoher Taktung und Teams, die unter realen Bedingungen arbeiten.

Dieses Projekt basiert auf einem **kernel-zentrierten Zustandsmodell**:
Die Benutzeroberfläche zeigt keinen Zustand an –  
sie **fragt ihn ab**.

---

## Was iMOPS ist – und was nicht

iMOPS ist **kein klassisches Task- oder Projektmanagement-Tool**.

- ❌ keine To-Do-Listen
- ❌ kein Gamification-System
- ❌ kein Workflow-Malbuch

iMOPS ist ein **deterministisches Arbeitssystem**, das Verantwortung,
Abhängigkeiten und Zustände erzwingt – ähnlich industrieller Steuerungssoftware.

> *Correct behavior made easy – incorrect behavior hard.*

---

## Kernidee

Der gesamte Anwendungszustand liegt in einem **zentralen In-Memory-Kernel**
(„TheBrain“), inspiriert von MUMPS/Globals:

- Single Source of Truth
- deterministisch
- offline-first
- crash-resistent
- auditfähig

Die UI ist **nur ein Terminal**.

---

## Architekturüberblick

