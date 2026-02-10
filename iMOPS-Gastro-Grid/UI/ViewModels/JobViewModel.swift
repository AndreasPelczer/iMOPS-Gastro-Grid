// ViewModels/JobViewModel.swift
// Paket 1 Phase B: Brain-backed statt CoreData

import Foundation
import Observation

@available(iOS 17.0, *)
@Observable
class JobViewModel {
    var jobID: String

    init(jobID: String) {
        self.jobID = jobID
    }

    var job: KernelAuftrag? {
        KernelAuftrag.load(id: jobID)
    }

    // MARK: - Status und Timer Logik

    func setStatus(_ newStatus: JobStatus) {
        KernelAuftrag.setStatus(id: jobID, newStatus)
    }

    // MARK: - Datenzugriff und Formatierung

    func calculateCurrentTotalTime(currentDate: Date = Date()) -> TimeInterval {
        guard let j = job else { return 0 }
        return j.calculateCurrentTotalTime(currentDate: currentDate)
    }

    func formattedTime(totalSeconds: TimeInterval) -> String {
        let seconds = Int(totalSeconds)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    // MARK: - CRUD

    func deleteJob() {
        KernelAuftrag.delete(id: jobID)
    }
}
