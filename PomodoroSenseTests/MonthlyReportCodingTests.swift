//
//  MonthlyReportCodingTests.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 13/10/2026.
//


//
//  MonthlyReportTests.swift
//  PomodoroSenseTests
//

import Testing
import Foundation
@testable import PomodoroSense

private func makeIsolatedDefaults() -> (UserDefaults, String) {
    let suiteName = "Test.MonthlyReport.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    return (defaults, suiteName)
}

private func cleanupDefaults(_ suiteName: String) {
    UserDefaults.standard.removePersistentDomain(forName: suiteName)
}

@Suite("MonthlyReport — Codable")
struct MonthlyReportCodingTests {

    @Test("Round-trip JSON preserva todos los campos")
    func roundTrip() throws {
        let report = MonthlyReport(
            year: 2025,
            month: 3,
            totalFocusMinutes: 1250,
            totalSessionsCompleted: 42,
            totalSessionsSkipped: 3,
            totalSessionsInterrupted: 2,
            bronzeEarned: 890,
            silverEarned: 12,
            goldEarned: 0,
            longestStreakInMonth: 18,
            activeDays: [1, 2, 5, 8, 12, 20]
        )

        let data = try JSONEncoder().encode(report)
        let decoded = try JSONDecoder().decode(MonthlyReport.self, from: data)

        #expect(decoded == report)
    }

    @Test("ID derivado es YYYY-MM con cero a la izquierda")
    func idFormat() {
        let r1 = MonthlyReport(year: 2025, month: 3, totalFocusMinutes: 0,
                               totalSessionsCompleted: 0, totalSessionsSkipped: 0,
                               totalSessionsInterrupted: 0, bronzeEarned: 0,
                               silverEarned: 0, goldEarned: 0,
                               longestStreakInMonth: 0, activeDays: [])
        #expect(r1.id == "2025-03")
    }

    @Test("totalSessions suma los 3 tipos")
    func totalSessions() {
        let r = MonthlyReport(year: 2025, month: 1, totalFocusMinutes: 0,
                              totalSessionsCompleted: 10, totalSessionsSkipped: 2,
                              totalSessionsInterrupted: 3, bronzeEarned: 0,
                              silverEarned: 0, goldEarned: 0,
                              longestStreakInMonth: 0, activeDays: [])
        #expect(r.totalSessions == 15)
    }
}

private func fixedDate(_ y: Int, _ m: Int, _ d: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: y, month: m, day: d))!
}

private func absoluteRecord(on date: Date) -> PomodoroSessionRecord {
    PomodoroSessionRecord(
        id: UUID(),
        ownerDeviceId: UUID(),
        dayStart: Calendar.current.startOfDay(for: date),
        timestamp: date,
        presetName: "T",
        focusMinutes: 30,
        sessionNumber: 1,
        totalSessions: 5,
        quality: 2
    )
}
@Suite("SessionStore — compactación de records")
@MainActor
struct SessionStoreCompactionTests {

    @Test("Records en meses completos antes del cutoff se compactan")
    func oldRecordsCompact() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)
        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 5)),
            absoluteRecord(on: fixedDate(2025, 1, 15)),
            absoluteRecord(on: fixedDate(2025, 1, 25))
        ])

        store.compactOldRecordsIfNeeded(now: now)

        #expect(store.records.isEmpty)
        #expect(store.monthlyReports.count == 1)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 3)
    }

    @Test("Records dentro de 90 días y en el mes del cutoff sobreviven")
    func recentRecordsSurvive() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)
        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 3, 10)),
            absoluteRecord(on: fixedDate(2025, 2, 10)),
            absoluteRecord(on: fixedDate(2025, 4, 20))
        ])

        store.compactOldRecordsIfNeeded(now: now)

        #expect(store.records.count == 3)
        #expect(store.monthlyReports.isEmpty)
    }

    @Test("Mezcla: enero compactado, febrero/marzo/abril sobreviven")
    func mixedRecords() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)
        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 10)),
            absoluteRecord(on: fixedDate(2025, 2, 10)),
            absoluteRecord(on: fixedDate(2025, 3, 10)),
            absoluteRecord(on: fixedDate(2025, 4, 10))
        ])

        store.compactOldRecordsIfNeeded(now: now)

        #expect(store.records.count == 3)
        let totalReported = store.monthlyReports.reduce(0) { $0 + $1.totalSessionsCompleted }
        #expect(totalReported == 1)
    }

    @Test("Segunda corrida no duplica reports")
    func idempotent() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)
        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 5)),
            absoluteRecord(on: fixedDate(2025, 1, 15))
        ])

        store.compactOldRecordsIfNeeded(now: now)
        #expect(store.monthlyReports.count == 1)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)

        store.compactOldRecordsIfNeeded(now: now)
        #expect(store.monthlyReports.count == 1)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)
    }

    @Test("Compactación atómica por mes completo")
    func boundaryMonthCompactsAtomically() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 1)),
            absoluteRecord(on: fixedDate(2025, 1, 5)),
            absoluteRecord(on: fixedDate(2025, 1, 20)),
            absoluteRecord(on: fixedDate(2025, 2, 10))
        ])

        // May 1 → cutoff = Jan 31. Enero no completo.
        store.compactOldRecordsIfNeeded(now: fixedDate(2025, 5, 1))
        #expect(store.records.count == 4)
        #expect(store.monthlyReports.isEmpty)

        // May 2 → cutoff = Feb 1. Enero completo. Febrero no.
        store.compactOldRecordsIfNeeded(now: fixedDate(2025, 5, 2))
        #expect(store.records.count == 1)
        #expect(store.records.first?.dayStart == Calendar.current.startOfDay(for: fixedDate(2025, 2, 10)))
        #expect(store.monthlyReports.count == 1)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 3)
    }

    @Test("Crash recovery: reporte existente + records stuck con MISMOS ids → purga")
    func crashRecoveryPurgesStuckRecords() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)

        let recs = [
            absoluteRecord(on: fixedDate(2025, 1, 5)),
            absoluteRecord(on: fixedDate(2025, 1, 15))
        ]
        store.insertRecordsForTest(recs)
        store.compactOldRecordsIfNeeded(now: now)
        #expect(store.records.isEmpty)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)

        store.insertRecordsForTest(recs)
        store.compactOldRecordsIfNeeded(now: now)

        #expect(store.records.isEmpty, "Crash recovery debe purgar")
        #expect(store.monthlyReports.count == 1)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)
    }

    @Test("Import tardío: reporte existente + agregados DISTINTOS → no purga")
    func lateImportWithDifferentAggregatesKeepsRecords() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { cleanupDefaults(suite) }

        let store = SessionStore(defaults: defaults)
        let now = fixedDate(2025, 5, 15)

        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 5)),
            absoluteRecord(on: fixedDate(2025, 1, 15))
        ])
        store.compactOldRecordsIfNeeded(now: now)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)

        store.insertRecordsForTest([
            absoluteRecord(on: fixedDate(2025, 1, 20)),
            absoluteRecord(on: fixedDate(2025, 1, 25)),
            absoluteRecord(on: fixedDate(2025, 1, 28))
        ])
        store.compactOldRecordsIfNeeded(now: now)

        #expect(store.records.count == 3)
        #expect(store.monthlyReports.first?.totalSessionsCompleted == 2)
    }
}
