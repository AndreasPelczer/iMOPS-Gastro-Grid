// Paket 1 Phase A: CoreData-frei (KernelEmployee statt @FetchRequest<Employee>).
//
//  CrewPlanningView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 5: Crew-Tab - Mitarbeiter verwalten + Auslastung sehen
//

import SwiftUI

// MARK: - Crew Planning (Hauptansicht)

struct CrewPlanningView: View {
    @State private var activeEmployees: [KernelEmployee] = []
    @State private var inactiveEmployees: [KernelEmployee] = []
    @State private var showAddSheet = false
    @State private var showInactive = false

    var body: some View {
        Group {
            if activeEmployees.isEmpty && inactiveEmployees.isEmpty {
                emptyState
            } else {
                crewList
            }
        }
        .navigationTitle("Crew")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showAddSheet = true } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddEmployeeSheet {
                reloadEmployees()
            }
        }
        .onAppear { reloadEmployees() }
    }

    private func reloadEmployees() {
        activeEmployees = KernelEmployee.loadActive()
        inactiveEmployees = KernelEmployee.loadInactive()
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)

            Text("Keine Mitarbeiter")
                .font(.title3.bold())

            Text("Lege dein Team an, um Auftraege gezielt\nzuweisen und die Auslastung zu sehen.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)

            Button { showAddSheet = true } label: {
                Label("Mitarbeiter anlegen", systemImage: "person.badge.plus")
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 8)
        }
    }

    // MARK: - Crew List

    private var crewList: some View {
        List {
            // Auslastungs-Header
            if !activeEmployees.isEmpty {
                Section {
                    CrewLoadSummary(employees: activeEmployees)
                }
            }

            // Aktive Mitarbeiter
            Section("Aktiv (\(activeEmployees.count))") {
                ForEach(activeEmployees) { emp in
                    NavigationLink {
                        EmployeeDetailView(employee: emp) {
                            reloadEmployees()
                        }
                    } label: {
                        EmployeeRowView(employee: emp)
                    }
                }
                .onDelete { offsets in
                    for idx in offsets {
                        let emp = activeEmployees[idx]
                        KernelEmployee.setActive(id: emp.id, active: false)
                    }
                    reloadEmployees()
                }
            }

            // Inaktive (toggle)
            if !inactiveEmployees.isEmpty {
                Section {
                    DisclosureGroup("Inaktiv (\(inactiveEmployees.count))", isExpanded: $showInactive) {
                        ForEach(inactiveEmployees) { emp in
                            HStack {
                                EmployeeRowView(employee: emp)
                                    .opacity(0.6)
                                Spacer()
                                Button("Aktivieren") {
                                    KernelEmployee.setActive(id: emp.id, active: true)
                                    reloadEmployees()
                                }
                                .font(.caption)
                                .buttonStyle(.bordered)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                KernelEmployee.delete(id: inactiveEmployees[idx].id)
                            }
                            reloadEmployees()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - Employee Row

struct EmployeeRowView: View {
    let employee: KernelEmployee

    var body: some View {
        HStack(spacing: 12) {
            // Avatar
            ZStack {
                Circle()
                    .fill(employee.aktiv ? Color.accentColor.opacity(0.15) : Color(.systemGray5))
                    .frame(width: 44, height: 44)
                Text(employee.initialen)
                    .font(.headline)
                    .foregroundStyle(employee.aktiv ? Color.accentColor : Color.secondary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(employee.name.isEmpty ? "Unbenannt" : employee.name)
                    .font(.body.weight(.medium))

                HStack(spacing: 8) {
                    Text(employee.rolleDisplayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if employee.openJobCount > 0 {
                        Label("\(employee.openJobCount) offen", systemImage: "tray.full")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }
}

// MARK: - Add Employee Sheet

struct AddEmployeeSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onSaved: () -> Void

    @State private var name: String = ""
    @State private var rolle: String = ""
    @State private var telefon: String = ""
    @State private var notiz: String = ""

    private let rollenVorschlaege = ["Koch", "Beistand", "Azubi", "Servicekraft", "Kuechenchef", "Spuele", "Logistik"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Person") {
                    TextField("Name *", text: $name)
                    TextField("Telefon", text: $telefon)
                        .keyboardType(.phonePad)
                }

                Section("Rolle") {
                    Picker("Rolle", selection: $rolle) {
                        Text("Keine").tag("")
                        ForEach(rollenVorschlaege, id: \.self) { r in
                            Text(r).tag(r)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("Notiz") {
                    TextField("Optional: Allergien, Einschraenkungen, etc.", text: $notiz, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Neuer Mitarbeiter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Speichern") { saveAndDismiss() }
                        .bold()
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func saveAndDismiss() {
        KernelEmployee.create(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            rolle: .mitarbeiter,
            telefon: telefon,
            notiz: notiz
        )
        onSaved()
        dismiss()
    }
}

// MARK: - Employee Detail

struct EmployeeDetailView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    let employee: KernelEmployee
    var onChanged: () -> Void

    @State private var isEditing = false
    @State private var editName: String = ""
    @State private var editRolle: String = ""
    @State private var editTelefon: String = ""
    @State private var editNotiz: String = ""
    @State private var openJobs: [KernelAuftrag] = []
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                profilCard
                if !openJobs.isEmpty { jobsCard }
                if !employee.notiz.isEmpty || isEditing { notizCard }

                // Director: Mitarbeiter entfernen
                if session.role == .director {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Mitarbeiter entfernen", systemImage: "person.badge.minus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 8)
                }
            }
            .padding()
        }
        .navigationTitle(employee.name.isEmpty ? "Mitarbeiter" : employee.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(isEditing ? "Speichern" : "Bearbeiten") {
                    if isEditing { saveChanges() } else { startEditing() }
                }
            }
        }
        .alert("Mitarbeiter entfernen?", isPresented: $showDeleteConfirm) {
            Button("Entfernen", role: .destructive) {
                KernelEmployee.delete(id: employee.id)
                onChanged()
                dismiss()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("\(employee.name) wird dauerhaft entfernt. Offene Auftraege bleiben bestehen.")
        }
        .onAppear {
            loadFields()
            openJobs = employee.loadOpenJobs()
        }
    }

    // MARK: - Profil Card

    private var profilCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 64, height: 64)
                    Text(employee.initialen)
                        .font(.title.bold())
                        .foregroundStyle(Color.accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    if isEditing {
                        TextField("Name", text: $editName)
                            .font(.title2.bold())
                            .textFieldStyle(.roundedBorder)
                    } else {
                        Text(employee.name)
                            .font(.title2.bold())
                    }

                    if isEditing {
                        TextField("Rolle", text: $editRolle)
                            .font(.subheadline)
                            .textFieldStyle(.roundedBorder)
                    } else {
                        Text(employee.rolleDisplayName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if isEditing {
                TextField("Telefon", text: $editTelefon)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.phonePad)
            } else if !employee.telefon.isEmpty {
                Label(employee.telefon, systemImage: "phone.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                statBadge(label: "Offen", count: openJobs.count, color: .orange)
                statBadge(label: "Status", text: employee.aktiv ? "Aktiv" : "Inaktiv",
                         color: employee.aktiv ? .green : .gray)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Offene Jobs Card

    private var jobsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Offene Auftraege (\(openJobs.count))")
                .font(.headline)

            ForEach(openJobs) { job in
                HStack(spacing: 10) {
                    Circle()
                        .fill(job.statusColor)
                        .frame(width: 10, height: 10)

                    Text(job.title.isEmpty ? "Auftrag" : job.title)
                        .font(.subheadline)
                        .lineLimit(1)

                    Spacer()

                    Text(job.status.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Notiz Card

    private var notizCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notiz")
                .font(.headline)

            if isEditing {
                TextEditor(text: $editNotiz)
                    .frame(minHeight: 80)
                    .padding(8)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Text(employee.notiz)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Helpers

    private func statBadge(label: String, count: Int, color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.title3.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func statBadge(label: String, text: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(text)
                .font(.caption.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func loadFields() {
        editName = employee.name
        editRolle = employee.rolleDisplayName
        editTelefon = employee.telefon
        editNotiz = employee.notiz
    }

    private func startEditing() {
        loadFields()
        isEditing = true
    }

    private func saveChanges() {
        KernelEmployee.update(
            id: employee.id,
            name: editName.trimmingCharacters(in: .whitespacesAndNewlines),
            rolle: editRolle,
            telefon: editTelefon,
            notiz: editNotiz
        )
        isEditing = false
        onChanged()
    }
}

// MARK: - Crew Load Summary (Auslastungs-Ueberblick)

struct CrewLoadSummary: View {
    let employees: [KernelEmployee]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Brigade-Auslastung", systemImage: "chart.bar.fill")
                .font(.headline)

            let data = employees.compactMap { emp -> LoadItem? in
                guard !emp.name.isEmpty else { return nil }
                return LoadItem(name: emp.name, count: emp.openJobCount)
            }

            if data.isEmpty {
                Text("Noch keine Auftraege zugewiesen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(data, id: \.name) { item in
                    HStack(spacing: 10) {
                        Text(item.name)
                            .font(.caption.weight(.medium))
                            .frame(width: 80, alignment: .leading)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.08))
                                    .frame(height: 12)

                                Capsule()
                                    .fill(item.count > 3 ? Color.red : (item.count > 1 ? Color.orange : Color.green))
                                    .frame(width: geo.size.width * min(CGFloat(item.count) / 5.0, 1.0), height: 12)
                            }
                        }
                        .frame(height: 12)

                        Text("\(item.count)")
                            .font(.caption.monospacedDigit().bold())
                            .frame(width: 24)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private struct LoadItem {
        let name: String
        let count: Int
    }
}
