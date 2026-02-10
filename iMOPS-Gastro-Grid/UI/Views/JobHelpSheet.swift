// Paket 1 Phase A: CoreData-frei (KernelAuftrag statt Auftrag).
import SwiftUI

struct JobHelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    let jobID: String
    var onSaved: () -> Void

    @State private var issueType: IssueType = .unclear
    @State private var message: String = ""
    @State private var markOnHold: Bool = true
    @State private var existingNote: String = ""

    enum IssueType: String, CaseIterable, Identifiable {
        case unclear = "Unklar"
        case missing = "Fehlt"
        case blocked = "Blockiert"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Schnell auswählen") {
                    Picker("Art", selection: $issueType) {
                        ForEach(IssueType.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Auftrag pausieren (On Hold)", isOn: $markOnHold)
                }

                Section("Kurz beschreiben") {
                    TextField("Was genau ist unklar / was fehlt?", text: $message, axis: .vertical)
                        .lineLimit(3...8)
                }

                Section {
                    Button {
                        saveHelpRequest()
                    } label: {
                        Text("Hilfe speichern")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle("Hilfe")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Schließen") { dismiss() }
                }
            }
        }
        .onAppear {
            if let job = KernelAuftrag.load(id: jobID) {
                existingNote = job.storageNote
                if !existingNote.isEmpty && message.isEmpty {
                    message = existingNote
                }
            }
        }
    }

    private func saveHelpRequest() {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .short)
        let prefix = "HILFE (\(issueType.rawValue)) – \(stamp): "

        let newText = (existingNote.isEmpty ? "" : existingNote + "\n") + prefix + message

        KernelAuftrag.update(id: jobID, storageNote: newText)

        if markOnHold {
            KernelAuftrag.setStatus(id: jobID, .onHold)
        }

        onSaved()
        dismiss()
    }
}
