//
//  TickDownViewModel.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import Foundation
import Combine

@MainActor
final class TickDownViewModel: ObservableObject {
    // Setup (editable antes de arrancar)
    @Published var days: Int = 0
    @Published var hours: Int = 1
    @Published var minutes: Int = 0
    @Published var seconds: Int = 0
    
    // Runtime
    @Published private(set) var isRunning = false
    @Published private(set) var isSetupMode = true
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var sessions: [TickDownSession] = []
    
    // Audio
    @Published var noiseId: Int = 0
    @Published var freqId: Int = 0
    @Published private(set) var currentTheme: PomodoroTheme = ThemeManager.getTheme(for: 0)
    
    // Internal
    private var ticker: Timer?
    private var startReferenceDate: Date?
    private var sessionStartedAt: Date?
    private var plannedDuration: TimeInterval = 0
    private var accumulatedElapsed: TimeInterval = 0
    private let sessionsKey = "tickDown.sessions"
    private let defaults: UserDefaults
    private static let minSessionDuration: TimeInterval = 10
    private static let maxDuration: TimeInterval = 365 * 24 * 3600
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadSessions()
        remaining = 0
    }
    
    var totalSetupSeconds: TimeInterval {
        Double(days) * 86400 + Double(hours) * 3600
            + Double(minutes) * 60 + Double(seconds)
    }
    
    var canStart: Bool { totalSetupSeconds >= Self.minSessionDuration }
    
    func adjust(_ field: TickDownField, by delta: Int) {
        guard isSetupMode else { return }
        switch field {
        case .days:    days    = min(max(days + delta, 0), 365)
        case .hours:   hours   = min(max(hours + delta, 0), 23)
        case .minutes: minutes = min(max(minutes + delta, 0), 59)
        case .seconds: seconds = min(max(seconds + delta, 0), 59)
        }
        clampTotal()
    }
    
    private func clampTotal() {
        while totalSetupSeconds > Self.maxDuration {
            if days > 0 { days -= 1 }
            else if hours > 0 { hours -= 1 }
            else if minutes > 0 { minutes -= 1 }
            else if seconds > 1 { seconds -= 1 }
            else { break }
        }
    }
    
    func start() {
        guard !isRunning, isSetupMode, canStart else { return }
        isSetupMode = false
        plannedDuration = totalSetupSeconds
        remaining = plannedDuration
        accumulatedElapsed = 0
        startReferenceDate = Date()
        sessionStartedAt = Date()
        isRunning = true
        startTicker()
        if noiseId != 0 || freqId != 0 {
            AudioManager.shared.playBackground(noiseId: noiseId, freqId: freqId)
        }
    }
    
    func toggleTimer() {
        isRunning ? pause() : resume()
    }
    
    private func pause() {
        guard isRunning else { return }
        if let ref = startReferenceDate {
            accumulatedElapsed += Date().timeIntervalSince(ref)
        }
        startReferenceDate = nil
        isRunning = false
        cancelTicker()
        remaining = max(0, plannedDuration - accumulatedElapsed)
        AudioManager.shared.pauseBackground()
    }
    
    private func resume() {
        guard !isRunning, !isSetupMode, remaining > 0 else { return }
        startReferenceDate = Date()
        isRunning = true
        startTicker()
        if noiseId != 0 || freqId != 0 {
            AudioManager.shared.playBackground(noiseId: noiseId, freqId: freqId)
        }
    }
    
    @discardableResult
    func finishSession() -> TickDownSession? {
        let wasRunning = isRunning
        if wasRunning, let ref = startReferenceDate {
            accumulatedElapsed += Date().timeIntervalSince(ref)
        }
        let endedAt = Date()
        let elapsed = accumulatedElapsed
        let planned = plannedDuration
        let started = sessionStartedAt ?? endedAt
        
        resetTimerState()
        AudioManager.shared.stopBackground()
        
        guard elapsed >= Self.minSessionDuration else { return nil }
        
        let completed = planned > 0 && elapsed >= planned - 0.5
        let session = TickDownSession(
            startedAt: started,
            endedAt: endedAt,
            plannedDuration: planned,
            elapsedDuration: elapsed,
            wasCompleted: completed,
            stopReason: completed ? "completed" : "manual"
        )
        sessions.insert(session, at: 0)
        persistSessions()
        return session
    }
    
    func discardSession() {
        resetTimerState()
        AudioManager.shared.stopBackground()
    }
    
    private func resetTimerState() {
        isRunning = false
        isSetupMode = true
        startReferenceDate = nil
        sessionStartedAt = nil
        accumulatedElapsed = 0
        plannedDuration = 0
        cancelTicker()
        remaining = 0
    }
    
    private func startTicker() {
        cancelTicker()
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }
    
    private func cancelTicker() {
        ticker?.invalidate()
        ticker = nil
    }
    
    private func tick() {
        guard isRunning, let ref = startReferenceDate else { return }
        let elapsed = accumulatedElapsed + Date().timeIntervalSince(ref)
        remaining = max(0, plannedDuration - elapsed)
        if remaining <= 0 {
            finishSession()
        }
    }
    
    func restartTickerIfNeeded() {
        guard isRunning, ticker == nil else { return }
        startTicker()
    }
    
    var formattedRemaining: String {
        let total = max(0, Int(remaining))
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if d > 0 { return String(format: "%dd %02d:%02d:%02d", d, h, m, s) }
        if h > 0 { return String(format: "%02d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
    
    var formattedSetup: String {
        let total = Int(totalSetupSeconds)
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if d > 0 { return String(format: "%dd %02d:%02d:%02d", d, h, m, s) }
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
    
    var progress: Double {
        guard plannedDuration > 0 else { return 1.0 }
        return max(0, min(1, remaining / plannedDuration))
    }
    
    func updateNoiseId(_ id: Int) {
        guard noiseId != id else { return }
        noiseId = id
        currentTheme = ThemeManager.getTheme(for: id)
        if isRunning { AudioManager.shared.playBackground(noiseId: id, freqId: freqId) }
    }
    
    func updateFreqId(_ id: Int) {
        guard freqId != id else { return }
        freqId = id
        if isRunning { AudioManager.shared.playBackground(noiseId: noiseId, freqId: id) }
    }
    
    func updateNote(for sessionId: UUID, note: String?) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionId }) else { return }
        let t = (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        sessions[idx].note = t.isEmpty ? nil : t
        persistSessions()
    }
    
    func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        persistSessions()
    }
    
    func clearHistory() {
        sessions.removeAll()
        persistSessions()
    }
    
    private func loadSessions() {
        guard let data = defaults.data(forKey: sessionsKey),
              let decoded = try? JSONDecoder().decode([TickDownSession].self, from: data)
        else { return }
        sessions = decoded
    }
    
    private func persistSessions() {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        defaults.set(data, forKey: sessionsKey)
    }
}

enum TickDownField: CaseIterable {
    case days, hours, minutes, seconds
    var label: String {
        switch self {
        case .days: return "DAYS"
        case .hours: return "HOURS"
        case .minutes: return "MIN"
        case .seconds: return "SEC"
        }
    }
    var maxValue: Int {
        switch self {
        case .days: return 365
        case .hours: return 23
        case .minutes: return 59
        case .seconds: return 59
        }
    }
}