// Views/CalendarStripView.swift
// Horizontaler Kalender-Strip mit Wochen-Scroll und Event-Dots

import SwiftUI

@available(iOS 17.0, *)
struct CalendarStripView: View {
    @Binding var selectedDate: Date?
    let eventDates: Set<DateComponents>

    // 4 Wochen zurueck, 4 Wochen voraus = 63 Tage
    private let dayRange = -28...28
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date())

    private var days: [Date] {
        dayRange.compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today)
        }
    }

    private var monthYearLabel: String {
        let ref = selectedDate ?? today
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: ref).capitalized
    }

    var body: some View {
        VStack(spacing: 4) {
            // Monat + Heute-Button
            HStack {
                Text(monthYearLabel)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if selectedDate != nil {
                    Button("Alle") {
                        withAnimation { selectedDate = nil }
                    }
                    .font(.subheadline)
                }
                Button {
                    withAnimation { selectedDate = today }
                } label: {
                    Text("Heute")
                        .font(.subheadline.weight(.medium))
                }
            }
            .padding(.horizontal)

            // Tages-Strip
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(days, id: \.self) { day in
                            DayCell(
                                date: day,
                                isSelected: isSameDay(day, selectedDate),
                                isToday: isSameDay(day, today),
                                hasEvents: hasEvents(on: day)
                            )
                            .id(day)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    if isSameDay(day, selectedDate) {
                                        selectedDate = nil // Deselect = Alle
                                    } else {
                                        selectedDate = day
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .onAppear {
                    // Scroll zu heute oder selectedDate
                    let target = selectedDate ?? today
                    proxy.scrollTo(target, anchor: .center)
                }
                .onChange(of: selectedDate) { _, newValue in
                    if let date = newValue {
                        withAnimation {
                            proxy.scrollTo(date, anchor: .center)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
        .background(Color(.systemBackground))
    }

    private func isSameDay(_ a: Date, _ b: Date?) -> Bool {
        guard let b else { return false }
        return calendar.isDate(a, inSameDayAs: b)
    }

    private func hasEvents(on date: Date) -> Bool {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return eventDates.contains(comps)
    }
}

// MARK: - DayCell

@available(iOS 17.0, *)
private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasEvents: Bool

    private let calendar = Calendar.current

    private var dayNumber: String {
        "\(calendar.component(.day, from: date))"
    }

    private var weekdayShort: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter.string(from: date)
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(weekdayShort)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(isSelected ? .white : .secondary)

            Text(dayNumber)
                .font(.system(size: 16, weight: isToday ? .bold : .regular))
                .foregroundStyle(isSelected ? .white : (isToday ? .accentColor : .primary))

            // Event-Dot
            Circle()
                .fill(hasEvents ? (isSelected ? Color.white : Color.accentColor) : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(width: 40, height: 52)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Color.accentColor : (isToday ? Color.accentColor.opacity(0.1) : Color.clear))
        )
    }
}
