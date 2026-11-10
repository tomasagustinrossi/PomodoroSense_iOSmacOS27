//
//  TimerViewModelLifecycleTests.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 13/10/2026.
//


//
//  TimerViewModelLifecycleTests.swift
//  PomodoroSenseTests
//

import Testing
import Foundation
@testable import PomodoroSense

@Suite("TimerViewModel — ciclo de vida")
@MainActor
struct TimerViewModelLifecycleTests {
    
    /// Limpia las keys de sesión de UserDefaults antes de crear un VM.
    /// Necesario porque `TimerViewModel.init()` restaura el estado desde
    /// UserDefaults, y otros tests pueden haber dejado basura.
    private func cleanSessionDefaults() {
        let keys = [
            "session_isRunning",
            "session_isBreak",
            "session_currentSession",
            "session_targetDate",
            "session_noiseId",
            "session_config",
            "session_secondsRemaining",
            "session_lastSaveTimestamp",
            "session_currentPresetRunId",
            "session_pendingPresetRecordIds",
            "session_presetHasSkip"
        ]
        keys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }

    @Test("sceneMovedToBackground no crashea en idle")
    func backgroundIdleIsSafe() {
        cleanSessionDefaults()

        let vm = TimerViewModel()
        vm.sceneMovedToBackground()
        #expect(vm.isRunning == false)

        cleanSessionDefaults()
    }

    @Test("sceneMovedToForeground no crashea en idle")
    func foregroundIdleIsSafe() {
        cleanSessionDefaults()

        let vm = TimerViewModel()
        vm.sceneMovedToForeground()
        #expect(vm.isRunning == false)

        cleanSessionDefaults()
    }

    @Test("Ciclo background → foreground mantiene estado consistente")
    func backgroundForegroundCycle() {
        cleanSessionDefaults()

        let vm = TimerViewModel()
        vm.sceneMovedToBackground()
        vm.sceneMovedToForeground()

        #expect(vm.isRunning == false)
        #expect(vm.currentSession == 1)

        cleanSessionDefaults()
    }

    @Test("clearPersistedSessionKeys limpia lastSaveTimestamp")
    func clearRemovesTimestamp() {
        UserDefaults.standard.set(1.0, forKey: "session_lastSaveTimestamp")
        TimerViewModel.clearPersistedSessionKeys()
        let value = UserDefaults.standard.double(forKey: "session_lastSaveTimestamp")
        #expect(value == 0, "Debe haberse limpiado")
    }
}
