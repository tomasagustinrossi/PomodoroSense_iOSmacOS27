import Foundation
import Combine
import UserNotifications

@MainActor
final class TickDownViewModel: ObservableObject {
    
    // MARK: - Phase
    enum Phase: Equatable {
        case setup
        case running   // incluye pausa
        case finished  // sesión completada naturalmente, esperando dismiss del usuario
    }
    
    // MARK: - Setup (solo horas, minutos, segundos — max 23:59:59)
    @Published var hours: Int = 0
    @Published var minutes: Int = 15
    @Published var seconds: Int = 0
    
    // MARK: - Runtime
    @Published private(set) var phase: Phase = .setup
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var sessions: [TickDownSession] = []
    @Published private(set) var presets: [TickDownPreset] = []
    @Published private(set) var finishedSession: TickDownSession? = nil
    
    // MARK: - Audio (encapsulado, siempre via update*)
    @Published private(set) var noiseId: Int = 0
    @Published private(set) var freqId: Int = 0
    @Published private(set) var currentTheme: PomodoroTheme = ThemeManager.getTheme(for: 0)
    
    // MARK: - Internos
    private var ticker: Timer?
    private var startReferenceDate: Date?
    private var sessionStartedAt: Date?
    private var plannedDuration: TimeInterval = 0
    private var accumulatedElapsed: TimeInterval = 0
    
    private let sessionsKey = "tickDown.sessions"
    private let presetsKey  = "tickDown.presets"
    private let defaults: UserDefaults
    
    private static let minSessionDuration: TimeInterval = 10
    private static let maxSessions = 500
    private static let tickInterval: TimeInterval = 0.25
    
    private static let notificationID = "tickdown.completed"
    
    // MARK: - Derivados
    
    var isSetupMode: Bool { phase == .setup }
    var isRunning: Bool { phase == .running && startReferenceDate != nil }
    var isFinished: Bool { phase == .finished }
    
    var totalSetupSeconds: TimeInterval {
        Double(hours) * 3600 + Double(minutes) * 60 + Double(seconds)
    }
    
    var canStart: Bool { totalSetupSeconds >= Self.minSessionDuration }
    
    var formattedRemaining: String {
        remaining.tickDownRemaining
    }
    
    var progress: Double {
        guard plannedDuration > 0 else { return 1.0 }
        return max(0, min(1, remaining / plannedDuration))
    }
    
    // MARK: - Init
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadSessions()
        loadPresets()
        remaining = 0
    }
    
    // MARK: - Ajustes (setup)
    
    func adjust(_ field: TickDownField, by delta: Int) {
        guard isSetupMode else { return }
        switch field {
        case .hours:   hours   = min(max(hours + delta, 0), 23)
        case .minutes: minutes = min(max(minutes + delta, 0), 59)
        case .seconds: seconds = min(max(seconds + delta, 0), 59)
        }
    }
    
    func set(_ field: TickDownField, to value: Int) {
        guard isSetupMode else { return }
        switch field {
        case .hours:   hours   = min(max(value, 0), 23)
        case .minutes: minutes = min(max(value, 0), 59)
        case .seconds: seconds = min(max(value, 0), 59)
        }
    }
    
    func applyPreset(_ preset: TickDownPreset) {
        guard isSetupMode else { return }   // 🚀 fix
        let total = Int(preset.duration)
        hours   = min(total / 3600, 23)
        minutes = (total % 3600) / 60
        seconds = total % 60
    }
    
    func saveCurrentAsPreset(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, canStart else { return }
        let preset = TickDownPreset(
            id: UUID(),
            name: trimmed.uppercased(),
            duration: totalSetupSeconds
        )
        presets.insert(preset, at: 0)
        persistPresets()
    }
    
    func deletePreset(id: UUID) {
        presets.removeAll { $0.id == id }
        persistPresets()
    }
    
    // MARK: - Start / Pause / Resume
    
    func start() {
        guard phase == .setup, canStart else { return }
        phase = .running
        finishedSession = nil
        plannedDuration = totalSetupSeconds
        remaining = plannedDuration
        accumulatedElapsed = 0
        startReferenceDate = Date()
        sessionStartedAt = Date()
        startTicker()
        scheduleCompletionNotification(after: plannedDuration)
        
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
        cancelTicker()
        remaining = max(0, plannedDuration - accumulatedElapsed)
        cancelCompletionNotification()
        AudioManager.shared.pauseBackground()
    }
    
    private func resume() {
        guard phase == .running, !isRunning, remaining > 0 else { return }
        startReferenceDate = Date()
        startTicker()
        scheduleCompletionNotification(after: remaining)
        if noiseId != 0 || freqId != 0 {
            AudioManager.shared.playBackground(noiseId: noiseId, freqId: freqId)
        }
    }
    
    // MARK: - Finish / Discard
    
    @discardableResult
    func finishSession() -> TickDownSession? {
        if isRunning, let ref = startReferenceDate {
            accumulatedElapsed += Date().timeIntervalSince(ref)
        }
        let endedAt = Date()
        let elapsed = accumulatedElapsed
        let planned = plannedDuration
        let started = sessionStartedAt ?? endedAt
        
        cancelTicker()
        cancelCompletionNotification()
        AudioManager.shared.stopBackground()
        
        guard elapsed >= Self.minSessionDuration else {
            resetToSetup()
            return nil
        }
        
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
        trimSessionsIfNeeded()
        persistSessions()
        
        // 🚀 Si completó naturalmente, mantenerlo visible hasta que el usuario lo descarte.
        if completed {
            finishedSession = session
            phase = .finished
        } else {
            resetToSetup()
        }
        return session
    }
    
    /// Solo para uso de la vista: vuelve al setup después de que el usuario vea "COMPLETED".
    func dismissCompletion() {
        guard phase == .finished else { return }
        resetToSetup()
    }
    
    /// Al presionar DISCARD durante el conteo.
    func discardSession() {
        cancelCompletionNotification()
        AudioManager.shared.stopBackground()
        resetToSetup()
    }
    
    private func resetToSetup() {
        phase = .setup
        startReferenceDate = nil
        sessionStartedAt = nil
        accumulatedElapsed = 0
        plannedDuration = 0
        cancelTicker()
        remaining = 0
        finishedSession = nil
    }
    
    // MARK: - Tick
    
    private func startTicker() {
        cancelTicker()
        let t = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.05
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
    
    /// 🚀 Llamado desde la vista cuando la app vuelve a foreground.
    /// Actualiza el display inmediatamente y reinicia el ticker si hace falta.
    func refreshOnForeground() {
        guard isRunning else { return }
        tick()
        if ticker == nil { startTicker() }
    }
    
    // MARK: - Audio
    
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
    
    // MARK: - Notes / History
    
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
    
    // MARK: - Notificación local
    
    private func scheduleCompletionNotification(after seconds: TimeInterval) {
        guard seconds > 0 else { return }
        
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        
        let content = UNMutableNotificationContent()
        content.title = "Tick Down finished"
        content.body = "Your countdown is done."
        content.sound = .default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.notificationID,
            content: content,
            trigger: trigger
        )
        center.add(request) { error in
            #if DEBUG
            if let error { print("⚠️ [TickDown] Notification error: \(error)") }
            #endif
        }
    }
    
    private func cancelCompletionNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }
    
    // MARK: - Persistence
    
    private func trimSessionsIfNeeded() {
        if sessions.count > Self.maxSessions {
            sessions = Array(sessions.prefix(Self.maxSessions))
        }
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
    
    private func loadPresets() {
        guard let data = defaults.data(forKey: presetsKey),
              let decoded = try? JSONDecoder().decode([TickDownPreset].self, from: data)
        else { return }
        presets = decoded
    }
    
    private func persistPresets() {
        guard let data = try? JSONEncoder().encode(presets) else { return }
        defaults.set(data, forKey: presetsKey)
    }
}

enum TickDownField: CaseIterable {
    case hours, minutes, seconds
    
    var label: String {
        switch self {
        case .hours: return "HOURS"
        case .minutes: return "MIN"
        case .seconds: return "SEC"
        }
    }
    
    /// 🚀 Nombre hablado para VoiceOver
    var spokenName: String {
        switch self {
        case .hours: return "Hours"
        case .minutes: return "Minutes"
        case .seconds: return "Seconds"
        }
    }
    
    var maxValue: Int {
        switch self {
        case .hours: return 23
        case .minutes, .seconds: return 59
        }
    }
}
