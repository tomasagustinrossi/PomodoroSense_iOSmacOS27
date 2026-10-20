//
//  WidgetCommandRawValueTests.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 20/10/2026.
//


//
//  WidgetCommandDecisionTests.swift
//  PomodoroSenseTests
//

import Testing
import Foundation
@testable import PomodoroSense

// MARK: - Contrato de raw values

@Suite("WidgetCommand — contrato de rawValues", .tags(.testIslaDinamicaA1))
struct WidgetCommandRawValueTests {

    @Test("PAUSE y RESUME tienen los rawValues esperados")
    func pauseResumeRawValues() {
        #expect(WidgetCommand.pause.rawValue == "PAUSE")
        #expect(WidgetCommand.resume.rawValue == "RESUME")
    }

    @Test("Los rawValues viejos NO cambiaron (compatibilidad)")
    func oldRawValuesUnchanged() {
        #expect(WidgetCommand.toggle.rawValue == "TOGGLE")
        #expect(WidgetCommand.skip.rawValue == "SKIP")
        #expect(WidgetCommand.stop.rawValue == "STOP")
        #expect(WidgetCommand.freeToggle.rawValue == "FREE_TOGGLE")
        #expect(WidgetCommand.freeStop.rawValue == "FREE_STOP")
        #expect(WidgetCommand.freePause.rawValue == "FREE_PAUSE")
        #expect(WidgetCommand.freeResume.rawValue == "FREE_RESUME")
    }

    @Test("WidgetCommand(rawValue:) reconoce los nuevos y rechaza basura")
    func rawValueInit() {
        #expect(WidgetCommand(rawValue: "PAUSE") == .pause)
        #expect(WidgetCommand(rawValue: "RESUME") == .resume)
        #expect(WidgetCommand(rawValue: "TOGGLE") == .toggle)
        #expect(WidgetCommand(rawValue: "GARBAGE") == nil)
    }
}

// MARK: - shouldPause

@Suite("WidgetCommandDecision — shouldPause", .tags(.testIslaDinamicaA1))
struct WidgetCommandDecisionPauseTests {

    @Test("Corriendo, local, sin preset terminado → pausa")
    func happyPath() {
        #expect(WidgetCommandDecision.shouldPause(
            isRunning: true, isMirror: false, isPresetFinished: false
        ) == true)
    }

    @Test("Ya pausado → no-op (idempotente)")
    func alreadyPaused() {
        #expect(WidgetCommandDecision.shouldPause(
            isRunning: false, isMirror: false, isPresetFinished: false
        ) == false)
    }

    @Test("Mirror → no-op (delega al Master)")
    func mirrorNoPause() {
        #expect(WidgetCommandDecision.shouldPause(
            isRunning: true, isMirror: true, isPresetFinished: false
        ) == false)
    }

    @Test("Preset terminado (reward abierto) → no-op")
    func presetFinishedNoPause() {
        #expect(WidgetCommandDecision.shouldPause(
            isRunning: true, isMirror: false, isPresetFinished: true
        ) == false)
    }
}

// MARK: - shouldResume

@Suite("WidgetCommandDecision — shouldResume", .tags(.testIslaDinamicaA1))
struct WidgetCommandDecisionResumeTests {

    @Test("Pausado con sesión activa → reanuda")
    func happyPath() {
        #expect(WidgetCommandDecision.shouldResume(
            isRunning: false, isActive: true, isMirror: false, isPresetFinished: false
        ) == true)
    }

    @Test("Ya corriendo → no-op (idempotente)")
    func alreadyRunning() {
        #expect(WidgetCommandDecision.shouldResume(
            isRunning: true, isActive: true, isMirror: false, isPresetFinished: false
        ) == false)
    }

    @Test("Idle sin sesión → no-op")
    func idleNoResume() {
        #expect(WidgetCommandDecision.shouldResume(
            isRunning: false, isActive: false, isMirror: false, isPresetFinished: false
        ) == false)
    }

    @Test("Mirror → no-op")
    func mirrorNoResume() {
        #expect(WidgetCommandDecision.shouldResume(
            isRunning: false, isActive: true, isMirror: true, isPresetFinished: false
        ) == false)
    }

    @Test("Preset terminado → no-op")
    func presetFinishedNoResume() {
        #expect(WidgetCommandDecision.shouldResume(
            isRunning: false, isActive: true, isMirror: false, isPresetFinished: true
        ) == false)
    }
}

// MARK: - commandFor(wasRunning:)

@Suite("WidgetCommandDecision — commandFor(wasRunning:)", .tags(.testIslaDinamicaA1))
struct WidgetCommandDecisionForLATests {

    @Test("LA corriendo → PAUSE")
    func runningGivesPause() {
        #expect(WidgetCommandDecision.commandFor(wasRunning: true) == .pause)
    }

    @Test("LA pausada → RESUME")
    func pausedGivesResume() {
        #expect(WidgetCommandDecision.commandFor(wasRunning: false) == .resume)
    }

    @Test("Sin LA → TOGGLE (fallback)")
    func noLiveActivityGivesToggle() {
        #expect(WidgetCommandDecision.commandFor(wasRunning: nil) == .toggle)
    }
}
