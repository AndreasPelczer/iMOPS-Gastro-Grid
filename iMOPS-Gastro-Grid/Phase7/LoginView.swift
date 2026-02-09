//
//  LoginView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.0: Login-Screen mit User-Kacheln + PIN-Eingabe
//
//  ┌─────────────────────────────────┐
//  │  Wer bist du?                   │
//  │                                 │
//  │  [Peter]  [Anna]  [Max]  [+]    │
//  │                                 │
//  │  PIN: [____]                    │
//  └─────────────────────────────────┘
//

import SwiftUI
import CoreData

@available(iOS 17.0, *)
struct LoginView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AppSession.self) private var session

    @FetchRequest(
        entity: Employee.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
        predicate: NSPredicate(format: "isActive == YES")
    )
    private var employees: FetchedResults<Employee>

    @State private var selectedEmployee: Employee?
    @State private var pinInput: String = ""
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var showAddEmployee: Bool = false
    @State private var showSetupPIN: Bool = false

    private let pinLength = 4

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()
            if employees.isEmpty {
                emptyState
            } else if selectedEmployee == nil {
                userTileGrid
            } else {
                pinEntrySection
            }
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $showAddEmployee) {
            LoginAddEmployeeSheet(context: viewContext)
        }
        .sheet(isPresented: $showSetupPIN) {
            if let emp = selectedEmployee {
                SetupPINSheet(employee: emp, context: viewContext) {
                    // Nach PIN-Setup direkt einloggen
                    performLogin(emp)
                }
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "fork.knife.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(Color.accentColor)
                .padding(.top, 40)

            Text("iMOPS")
                .font(.largeTitle.bold())

            Text("Wer bist du?")
                .font(.title3)
                .foregroundStyle(.secondary)
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
    }

    // MARK: - User Tile Grid

    private var userTileGrid: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 120, maximum: 160), spacing: 16)
            ], spacing: 16) {
                ForEach(Array(employees)) { employee in
                    UserTile(employee: employee) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedEmployee = employee
                            pinInput = ""
                            showError = false
                        }
                    }
                }

                // Plus-Kachel: Neuen MA anlegen
                Button {
                    showAddEmployee = true
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.secondary)
                        Text("Neu")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minWidth: 120, minHeight: 120)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(20)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "person.badge.plus")
                .font(.system(size: 50))
                .foregroundStyle(.secondary)
            Text("Noch keine Mitarbeiter angelegt")
                .font(.headline)
            Text("Erstelle den ersten Mitarbeiter, um loszulegen.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Mitarbeiter anlegen") {
                showAddEmployee = true
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
    }

    // MARK: - PIN Entry

    private var pinEntrySection: some View {
        VStack(spacing: 24) {
            Spacer()

            // Zurueck-Button + Mitarbeiter-Name
            Button {
                withAnimation {
                    selectedEmployee = nil
                    pinInput = ""
                    showError = false
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                    Text("Zurueck")
                }
                .font(.subheadline)
            }

            if let emp = selectedEmployee {
                VStack(spacing: 8) {
                    Image(systemName: emp.phase7Rolle.sfSymbol)
                        .font(.system(size: 44))
                        .foregroundStyle(Color.accentColor)
                    Text(emp.name ?? "?")
                        .font(.title2.bold())
                    Text(emp.phase7Rolle.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Keine PIN gesetzt? Setup anbieten
            if let emp = selectedEmployee, !emp.hatPIN {
                VStack(spacing: 12) {
                    Text("Noch keine PIN gesetzt")
                        .foregroundStyle(.secondary)
                    Button("PIN einrichten") {
                        showSetupPIN = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                // PIN-Dots
                HStack(spacing: 16) {
                    ForEach(0..<pinLength, id: \.self) { index in
                        Circle()
                            .fill(index < pinInput.count ? Color.accentColor : Color(.systemGray4))
                            .frame(width: 20, height: 20)
                    }
                }

                if showError {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                // Ziffernblock
                pinPad
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - PIN Pad

    private var pinPad: some View {
        VStack(spacing: 12) {
            ForEach(0..<3) { row in
                HStack(spacing: 16) {
                    ForEach(1...3, id: \.self) { col in
                        let digit = row * 3 + col
                        pinButton(String(digit))
                    }
                }
            }
            HStack(spacing: 16) {
                // Leerer Platz links
                Color.clear
                    .frame(width: 72, height: 52)

                pinButton("0")

                // Loeschen
                Button {
                    if !pinInput.isEmpty {
                        pinInput.removeLast()
                        showError = false
                    }
                } label: {
                    Image(systemName: "delete.left")
                        .font(.title3)
                        .frame(width: 72, height: 52)
                }
            }
        }
    }

    private func pinButton(_ digit: String) -> some View {
        Button {
            guard pinInput.count < pinLength else { return }
            pinInput += digit
            if pinInput.count == pinLength {
                validatePIN()
            }
        } label: {
            Text(digit)
                .font(.title2.bold())
                .frame(width: 72, height: 52)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Validation

    private func validatePIN() {
        guard let emp = selectedEmployee else { return }

        if emp.verifyPIN(pinInput) {
            performLogin(emp)
        } else {
            showError = true
            errorMessage = "Falsche PIN"
            pinInput = ""

            // Fehlgeschlagenen Login loggen
            TheBrain.shared.auditTrail?.log(
                action: "LOGIN_FAILED",
                userId: emp.id?.uuidString ?? "?",
                details: "PIN falsch",
                actorType: "user",
                result: "DENIED"
            )
        }
    }

    private func performLogin(_ emp: Employee) {
        guard let uid = emp.id else { return }
        emp.syncToTheBrain()
        session.login(
            employeeID: uid,
            name: emp.name ?? "?",
            rolle: emp.phase7Rolle
        )
    }
}

// MARK: - UserTile

@available(iOS 17.0, *)
private struct UserTile: View {
    let employee: Employee
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(rolleColor.opacity(0.15))
                        .frame(width: 56, height: 56)
                    Text(initialen)
                        .font(.title2.bold())
                        .foregroundStyle(rolleColor)
                }

                Text(employee.name ?? "?")
                    .font(.subheadline.bold())
                    .lineLimit(1)

                Text(employee.phase7Rolle.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(minWidth: 120, minHeight: 120)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var initialen: String {
        guard let name = employee.name else { return "?" }
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    private var rolleColor: Color {
        switch employee.phase7Rolle {
        case .mitarbeiter: return .blue
        case .schichtleiter: return .orange
        case .dispatcher: return .purple
        case .admin: return .red
        }
    }
}

// MARK: - LoginAddEmployeeSheet

@available(iOS 17.0, *)
private struct LoginAddEmployeeSheet: View {
    let context: NSManagedObjectContext
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var rolle: Rolle = .mitarbeiter
    @State private var pin: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Vor- und Nachname", text: $name)
                        .autocorrectionDisabled()
                }

                Section("Rolle") {
                    Picker("Rolle", selection: $rolle) {
                        ForEach(Rolle.allCases) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                }

                Section("PIN (4-stellig)") {
                    SecureField("PIN", text: $pin)
                        .keyboardType(.numberPad)
                }
            }
            .navigationTitle("Neuer Mitarbeiter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Anlegen") { createEmployee() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || pin.count != 4)
                }
            }
        }
    }

    private func createEmployee() {
        let emp = Employee(context: context)
        emp.id = UUID()
        emp.name = name.trimmingCharacters(in: .whitespaces)
        emp.rolle = rolle.stringValue
        emp.isActive = true
        emp.setPIN(pin)

        do {
            try context.save()
            emp.syncToTheBrain()

            TheBrain.shared.auditTrail?.log(
                action: "EMPLOYEE_CREATED",
                userId: emp.id?.uuidString ?? "SYSTEM",
                details: "Name: \(emp.name ?? "?"), Rolle: \(rolle.displayName)",
                actorType: "system",
                result: "OK"
            )
        } catch {
            print("iMOPS-ERROR: Employee erstellen fehlgeschlagen: \(error)")
        }

        dismiss()
    }
}

// MARK: - SetupPINSheet

@available(iOS 17.0, *)
private struct SetupPINSheet: View {
    let employee: Employee
    let context: NSManagedObjectContext
    let onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var pin: String = ""
    @State private var pinConfirm: String = ""
    @State private var showMismatch = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("PIN fuer \(employee.name ?? "?") einrichten")
                        .font(.headline)
                }
                Section("Neue PIN (4 Ziffern)") {
                    SecureField("PIN", text: $pin)
                        .keyboardType(.numberPad)
                }
                Section("PIN bestaetigen") {
                    SecureField("PIN wiederholen", text: $pinConfirm)
                        .keyboardType(.numberPad)
                }
                if showMismatch {
                    Section {
                        Text("PINs stimmen nicht ueberein")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("PIN einrichten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { savePIN() }
                        .disabled(pin.count != 4 || pinConfirm.count != 4)
                }
            }
        }
    }

    private func savePIN() {
        guard pin == pinConfirm else {
            showMismatch = true
            return
        }
        employee.setPIN(pin)
        do {
            try context.save()
            dismiss()
            onComplete()
        } catch {
            print("iMOPS-ERROR: PIN speichern fehlgeschlagen: \(error)")
        }
    }
}
