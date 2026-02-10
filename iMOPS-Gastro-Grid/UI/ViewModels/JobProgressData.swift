// ViewModels/JobProgressData.swift
// Paket 1 Phase B: Brain-backed statt CoreData

import Foundation

@available(iOS 17.0, *)
struct EventJobProgressData {
    let totalJobs: Int
    let completedCount: Int
    let inProgressCount: Int
    let pendingCount: Int
    let onHoldCount: Int

    init(event: KernelEvent) {
        let jobs = event.loadJobs()
        self.totalJobs = jobs.count
        self.completedCount = jobs.filter { $0.status == .completed }.count
        self.inProgressCount = jobs.filter { $0.status == .inProgress }.count
        self.pendingCount = jobs.filter { $0.status == .pending }.count
        self.onHoldCount = jobs.filter { $0.status == .onHold }.count
    }
}
