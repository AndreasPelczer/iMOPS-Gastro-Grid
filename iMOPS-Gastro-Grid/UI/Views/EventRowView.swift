// Views/EventRowView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct EventRowView: View {
    let event: KernelEvent

    private var progress: EventJobProgressData {
        EventJobProgressData(event: event)
    }

    private func widthRatio(for count: Int) -> CGFloat {
        guard progress.totalJobs > 0 else { return 0 }
        return CGFloat(count) / CGFloat(progress.totalJobs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(event.titel)
                    .font(.headline)
                Spacer()
                if let startTime = event.eventStartTime {
                    Text(startTime, style: .date)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            if progress.totalJobs > 0 {
                HStack(spacing: 0) {
                    GeometryReader { proxy in
                        HStack(spacing: 0) {
                            let totalWidth = proxy.size.width
                            Color.green
                                .frame(width: totalWidth * widthRatio(for: progress.completedCount))
                            Color.orange
                                .frame(width: totalWidth * widthRatio(for: progress.inProgressCount))
                            Color.red
                                .frame(width: totalWidth * widthRatio(for: progress.onHoldCount))
                            Color.blue
                                .frame(width: totalWidth * widthRatio(for: progress.pendingCount))
                            Color(.systemGray5)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .frame(height: 6)
                }
            } else {
                Text("Keine Auftraege vorhanden")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
