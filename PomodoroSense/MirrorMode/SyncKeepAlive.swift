//
//  SyncKeepAlive.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 17/10/2026.
//


//
//  SyncKeepAlive.swift
//  PomodoroSense
//
//  Mantiene viva la app en segundo plano (solo iOS) mientras hay una sesión de sync
//  Master/Mirror activa, para que el socket siga entregando mensajes y la Live Activity
//  se actualice en el momento.
//
//  POR QUÉ: iOS suspende la app unos segundos después de pasar a segundo plano. Suspendida,
//  no recibe nada por la red: la isla del Mirror queda con el `targetDate` viejo y su contador
//  (que dibuja el sistema, no la app) sigue corriendo aunque el Master ya pausó.
//
//  CÓMO: un motor de audio dedicado que reproduce un buffer de SILENCIO en loop. Necesita
//  `UIBackgroundModes → audio` en el Info.plist (el mismo que ya usa el ruido de fondo).
//  Es independiente de `AudioManager` (no toca su ambiente ni sus binaurales).
//
import AVFoundation

@MainActor
final class SyncKeepAlive {

    static let shared = SyncKeepAlive()
    private var reasons = Set<String>()
    
    func setEnabled(_ enabled: Bool, reason: String = "sync") {
        #if os(iOS)
        if enabled { reasons.insert(reason) } else { reasons.remove(reason) }
        let shouldRun = !reasons.isEmpty
        guard shouldRun != requested else { return }
        requested = shouldRun
        shouldRun ? start() : stop()
        #endif
    }

    private var requested = false

    #if os(iOS)
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var graphBuilt = false
    /// Buffer de silencio. Se vuelve a programar en cada arranque: no dependemos de que
    /// el player conserve su cola después de `engine.stop()`.
    private var silence: AVAudioPCMBuffer?
    private var observers: [NSObjectProtocol] = []
    #endif

    private init() {}

    #if os(iOS)

    private func buildGraphIfNeeded() throws {
        guard !graphBuilt else { return }

        // Formato estándar estéreo 44.1 kHz float.
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2) else {
            print("⚠️ [SyncKeepAlive] No se pudo crear AVAudioFormat")
            return
        }

        engine.attach(player)
        try engine.connectNode(player, to: engine.mainMixerNode, format: format)

        // Buffer de 1 segundo con todos los samples en 0.
        let frameCount = AVAudioFrameCount(format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            print("⚠️ [SyncKeepAlive] No se pudo crear AVAudioPCMBuffer")
            return
        }
        buffer.frameLength = frameCount
        silence = buffer

        graphBuilt = true
        setupInterruptionObserver()
    }

    private func start() {
        do {
            try buildGraphIfNeeded()
            guard let silence else { return }
            // No pisamos la categoría si AudioManager ya configuró una (ambos usan .playback).
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback {
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            }
            try session.setActive(true)

            if !engine.isRunning {
                try engine.start()
            }

            player.stop()
            player.scheduleBuffer(silence, at: nil, options: .loops, completionHandler: nil)
            try player.playAudio()

            #if DEBUG
            print("🔈 [SyncKeepAlive] Audio keep-alive activo")
            #endif
        } catch {
            print("❌ [SyncKeepAlive] Error al iniciar keep-alive: \(error.localizedDescription)")
        }
    }

    private func stop() {
        guard engine.isRunning || player.isPlaying else { return }
        player.stop()
        engine.stop()

        #if DEBUG
        print("🔈 [SyncKeepAlive] Audio keep-alive detenido")
        #endif
    }

    private func setupInterruptionObserver() {
        if #available(iOS 27, *) {
            let observer = NotificationCenter.default.addObserver(
                forName: AVAudioSession.resumptionRecommendationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let context = notification.userInfo?[AVAudioSession.resumptionContextKey]
                    as? AVAudioSession.ResumptionContext,
                    context.recommendation == .shouldResume else { return }
                Task { @MainActor [weak self] in
                    self?.resumeIfRequested()
                }
            }
            observers.append(observer)
        } else {
            let observer = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let optionsValue = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
                      AVAudioSession.InterruptionOptions(rawValue: optionsValue).contains(.shouldResume) else { return }
                Task { @MainActor [weak self] in
                    self?.resumeIfRequested()
                }
            }
            observers.append(observer)
        }
    }

    private func resumeIfRequested() {
        guard requested else { return }
        start()
    }

    #endif
}
