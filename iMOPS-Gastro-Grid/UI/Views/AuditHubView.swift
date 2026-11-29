//
//  AuditHubView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 1 Audit-Ready: Einstiegsseite für Audit, Integrität und Export.
//  Phase 4: Erweitert um Hygiene, Dokumentation, Betriebsprüfung (PRPs).
//  Phase 6.5: Rollen-basierte Sichtbarkeit.
//  Phase 6.6: Audit-Abfrage (AuditQueryView).
//    - Übersicht + Hygiene & Dokumentation: alle Rollen
//    - Betriebsprüfung + HACCP Compliance + Audit-Abfrage: nur dispatcher/director
//  Alle Module sind max. 2 Taps entfernt.
//

import SwiftUI
import SwiftData

@available(iOS 17.0, *)
struct AuditHubView: View {
    @Environment(AppSession.self) private var session
    let brain = TheBrain.shared

    var body: some View {
        List {
            // Phase 6: Hygiene-Cockpit (Ampel-Übersicht) — alle Rollen
            Section {
                NavigationLink {
                    HygieneCockpitView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.title2)
                            .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hygiene-Cockpit")
                                .font(.headline)
                            Text("Live-Status aller HACCP-Bereiche")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Übersicht")
            }

            // Phase 4: Hygiene & Dokumentation (1 Tap → Modul) — alle Rollen
            Section {
                NavigationLink {
                    CleaningDashboardView()
                } label: {
                    Label("Reinigung", systemImage: "sparkles")
                }

                NavigationLink {
                    PestControlMapView()
                } label: {
                    Label("Schädlingskontrolle", systemImage: "ant.fill")
                }

                NavigationLink {
                    SupplierListView()
                } label: {
                    Label("Lieferanten", systemImage: "truck.box.fill")
                }

                NavigationLink {
                    AllergenMatrixView()
                } label: {
                    Label("Allergene", systemImage: "allergens")
                }

                // 28.11.2026: Rezepte eintragen, Allergene daraus rechnen lassen
                NavigationLink {
                    RezeptEditorView()
                } label: {
                    Label("Rezepte & Allergene", systemImage: "list.bullet.rectangle")
                }

                // 29.11.2026: Lieferanten-Etikett fotografieren, Vorschlag bestaetigen
                NavigationLink {
                    EtikettScannerView()
                } label: {
                    Label("Etikett lesen", systemImage: "camera.viewfinder")
                }
            } header: {
                Text("Hygiene & Dokumentation")
            }

            // Phase 4: Betriebsprüfung — nur dispatcher/director
            if session.role == .dispatcher || session.role == .director {
                Section {
                    NavigationLink {
                        AuditPlanView()
                    } label: {
                        Label("Interne Audits", systemImage: "checklist")
                    }

                    NavigationLink {
                        RecallSimulationView()
                    } label: {
                        Label("Rückruf-Übung", systemImage: "arrow.uturn.backward.circle")
                    }

                    NavigationLink {
                        FoodDefenceCheckView()
                    } label: {
                        Label("Food Defence", systemImage: "lock.shield")
                    }

                    NavigationLink {
                        FoodFraudListView()
                    } label: {
                        Label("Food Fraud", systemImage: "exclamationmark.shield")
                    }

                    NavigationLink {
                        KPIDashboardView()
                    } label: {
                        Label("KPIs", systemImage: "chart.bar.fill")
                    }
                } header: {
                    Text("Betriebsprüfung")
                }
            }

            // Phase 1: HACCP Compliance — nur dispatcher/director
            if session.role == .dispatcher || session.role == .director {
                Section {
                    // Phase 6.6: Audit-Abfrage
                    NavigationLink {
                        AuditQueryView()
                    } label: {
                        Label("Audit-Abfrage", systemImage: "magnifyingglass.circle")
                    }

                    NavigationLink {
                        AuditLogView(auditTrail: brain.auditTrail)
                    } label: {
                        Label("Audit-Log", systemImage: "list.bullet.rectangle")
                    }

                    NavigationLink {
                        IntegrityView(
                            auditTrail: brain.auditTrail,
                            journal: brain.journal
                        )
                    } label: {
                        Label("Integritätsprüfung", systemImage: "checkmark.shield")
                    }

                    NavigationLink {
                        ExportView(
                            auditTrail: brain.auditTrail,
                            journal: brain.journal,
                            brain: brain
                        )
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                } header: {
                    Text("HACCP Compliance")
                } footer: {
                    Text("Audit-fähiges System für IFS Food 8 / FSSC 22000. Alle Aktionen werden revisionssicher protokolliert.")
                        .font(.caption2)
                }
            }

            // Quick Stats — alle Rollen
            Section {
                LabeledContent("iMOPS Version") {
                    Text(HACCPExporter.iMOPSVersion)
                        .font(.caption.monospaced())
                }

                LabeledContent("Audit-Einträge") {
                    Text("\(brain.auditTrail?.entryCount ?? 0)")
                        .font(.caption.monospaced())
                }

                if let lastCheck = IntegrityVerifier.loadLastCheckResult() {
                    LabeledContent("Letzter Check") {
                        HStack(spacing: 4) {
                            Image(systemName: lastCheck.isValid ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .foregroundStyle(lastCheck.isValid
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color(red: 0.91, green: 0.35, blue: 0.24))
                            Text(lastCheck.date, style: .relative)
                                .font(.caption)
                        }
                    }
                }

                // Phase 6.5: Betriebsname anzeigen
                if let name: String = brain.get("^BETRIEB.NAME") {
                    LabeledContent("Betrieb") {
                        Text(name)
                            .font(.caption)
                    }
                }
            } header: {
                Text("Status")
            }
        }
        .navigationTitle("Audit")
    }
}
