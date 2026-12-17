import AVFoundation
import Foundation
import OSLog

@MainActor
final class AudioManager: AudioEngineProtocol {
    static let shared = AudioManager()
    

    // MARK: - Subsistemas
    private let binauralManager = BinauralManager()

    // Motor dedicado a los archivos de ambiente (streaming + loop).
    private let ambienceEngine = AVAudioEngine()
    private let ambiencePlayerNode = AVAudioPlayerNode()
    private let ambienceMixer = AVAudioMixerNode()
    private var loadedFiles: [Int: AVAudioFile] = [:]     // cache por soundId
    private var currentAmbienceId: Int?                    // qué archivo está sonando
    private var ambienceIsPrimed = false
    private let shopBGM = BGMTrack(volumeKey: "shop_bgm_volume")
    private let ownedBGM = BGMTrack(volumeKey: "owned_bgm_volume")
    private var allBGM: [BGMTrack] { [shopBGM, ownedBGM] }
    private let audioLogger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.tomiirossi.PomodoroSense",
        category: "AudioManager"
    )
    private var isMuted: Bool = false
    private var activeBGM: BGMTrack? = nil

    // SFX: un player por efecto, reutilizado (antes se creaba y decodificaba uno en cada disparo,
    // incluido el countdown que suena cada segundo en los últimos 10 s).
    private var sfxPlayers: [String: AVAudioPlayer] = [:]

    // Estado
    private var currentNoiseId: Int?
    private var currentFreqId: Int?

    // Fade
    private var ambienceFadeTimer: Timer?
    private var ambienceDesiredVolume: Float = AudioManager.defaultAmbienceSliderVolume
    var isTimerAudioPlaying: Bool {
            return binauralManager.isPlaying || ambiencePlayerNode.isPlaying
        }

    // MARK: - Constantes
    static let defaultAmbienceSliderVolume: Float = 0.65
    private static let ambienceFileExtension = "m4a"

    private static var fadeInDuration: TimeInterval    { AudioBalance.ambienceFadeIn }
    private static var fadeOutDuration: TimeInterval   { AudioBalance.ambienceFadeOut }
    private static var pauseFadeDuration: TimeInterval { AudioBalance.ambiencePauseFade }

    /// Valor por defecto del slider (0–1).
    static var defaultNatureSliderVolume: Float { AudioBalance.defaultAmbienceVolume }

    /// Nombre base del archivo. El usuario debe agregar `nature_ambience.m4a` al bundle.
    private static let natureFileBaseName = "nature_ambience"
    private static let natureFileExtension = "m4a"

    private init() {
        configureAndActivateSession()
        setupAmbienceGraph()
        isMuted = UserDefaults.standard.bool(forKey: "app.isMuted")
        for track in allBGM { track.isMuted = isMuted }
        // Nota: ya no preload. Los archivos se cargan on-demand.
    }

    // MARK: - Sesión

    func configureAndActivateSession() {
        Task {
            do {
                try await AudioPlatform.activateSession(mixWithOthers: true, ioBuffer: 0.04)
            } catch {
                print("Error configurando/activando sesión: \(error.localizedDescription)")
            }
        }
    }

    func deactivateSession() {
        Task {
            do {
                try await AudioPlatform.deactivateSession()
            } catch {
                print("Error desactivando sesión: \(error.localizedDescription)")
            }
        }
    }

    func keepAppAlive(enable: Bool) {
        SyncKeepAlive.shared.setEnabled(enable, reason: "timer")
    }

    // MARK: - Grafo

    private func setupAmbienceGraph() {
        ambienceEngine.attach(ambiencePlayerNode)
        ambienceEngine.attach(ambienceMixer)

        let sr = ambienceEngine.outputNode.outputFormat(forBus: 0).sampleRate
        let format = AVAudioFormat(standardFormatWithSampleRate: sr > 0 ? sr : 44_100, channels: 2)!

        do {
            // iOS/macOS 27: `connect(_:to:format:)` quedó deprecado; la versión nueva lanza.
            try ambienceEngine.connectNode(ambiencePlayerNode, to: ambienceMixer, format: format)
            try ambienceEngine.connectNode(ambienceMixer, to: ambienceEngine.mainMixerNode, format: format)
        } catch {
            print("Error conectando el grafo de ambiente: \(error.localizedDescription)")
        }

        ambienceMixer.outputVolume = 0
        ambienceEngine.mainMixerNode.outputVolume = 1
    }

    /// `AVAudioPlayerNode.play()` quedó deprecado en 27; `playAudio()` lanza.
    @discardableResult
    private func startAmbiencePlayer() -> Bool {
        do {
            if #available(iOS 27.0, *) {
                try ambiencePlayerNode.playAudio()
            } else {
                // Fallback on earlier versions
            }
            return true
        } catch {
            print("Error iniciando el player de ambiente: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Carga de archivos (lazy + cache)

    private func loadFile(for soundId: Int) -> AVAudioFile? {
        if let cached = loadedFiles[soundId] { return cached }

        var fileName: String? = nil
        
        // 1. Prioridad al catálogo de canciones
        if let unlockable = UnlockableSoundCatalog.all.first(where: { $0.id == soundId }) {
            fileName = unlockable.fileName
        } else {
            // 2. Fallback a los ruidos normales
            fileName = AmbientSound.from(id: soundId).fileName
        }

        guard let fileName = fileName else { return nil }
        
        var foundURL: URL?
        for ext in ["m4a", "mp3", "wav"] {
            if let url = Bundle.main.url(forResource: fileName, withExtension: ext) {
                foundURL = url
                break
            }
        }
        
        guard let url = foundURL else {
            audioLogger.error("Archivo de audio no encontrado: '\(fileName, privacy: .public)' (intentado .m4a/.mp3/.wav)")
            return nil
        }

        do {
            let file = try AVAudioFile(forReading: url)
            loadedFiles[soundId] = file
            return file
        } catch {
            return nil
        }
    }

    /// Encola dos reproducciones del archivo y re-encola una cada vez que una termina.
    /// Resultado: loop continuo sin gap perceptible, con un solo nodo.
    private func primeAmbienceLoop(soundId: Int) {
        scheduleChunk(soundId: soundId)
        scheduleChunk(soundId: soundId)
        ambienceIsPrimed = true
    }

    private func scheduleChunk(soundId: Int) {
        guard let file = loadedFiles[soundId] else { return }
        ambiencePlayerNode.scheduleFile(file, at: nil) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self = self,
                      self.ambienceIsPrimed,
                      self.currentAmbienceId == soundId else { return }
                self.scheduleChunk(soundId: soundId)
            }
        }
    }

    // MARK: - Reproducción de naturaleza

    private func playAmbience(soundId: Int) {
        guard loadFile(for: soundId) != nil else { return }

        // Mismo sonido ya sonando → sólo resumimos si estaba pausado.
        if soundId == currentAmbienceId && ambienceIsPrimed {
            if !ambienceEngine.isRunning {
                do { try ambienceEngine.start() }
                catch {
                    print("Error reiniciando motor de ambiente: \(error.localizedDescription)")
                    return
                }
            }
            if !ambiencePlayerNode.isPlaying { startAmbiencePlayer() }
            if !isMuted {
                fadeAmbienceVolume(to: ambienceDesiredVolume, duration: Self.fadeInDuration)
            }
            return
        }

        // Cambio de sonido: paramos el anterior y empezamos el nuevo.
        ambiencePlayerNode.stop()
        ambienceIsPrimed = false
        currentAmbienceId = soundId
        primeAmbienceLoop(soundId: soundId)

        if !ambienceEngine.isRunning {
            do { try ambienceEngine.start() }
            catch {
                print("Error iniciando motor de ambiente: \(error.localizedDescription)")
                return
            }
        }

        guard startAmbiencePlayer() else { return }
        if !isMuted {
            fadeAmbienceVolume(to: ambienceDesiredVolume, duration: Self.fadeInDuration)
        }
    }

    private func pauseAmbience() {
        guard ambiencePlayerNode.isPlaying else { return }
        fadeAmbienceVolume(to: 0, duration: Self.pauseFadeDuration) { [weak self] in
            guard let self = self else { return }
            self.ambiencePlayerNode.pause()
            // Paramos el engine: en pausa no hay razón para mantener los
            // buffers y threads activos. Se reconstruye en el próximo play.
            if self.ambienceEngine.isRunning {
                self.ambienceEngine.stop()
            }
        }
    }

    private func stopAmbience() {
        if ambienceMixer.outputVolume < 0.001 && !ambiencePlayerNode.isPlaying {
            ambiencePlayerNode.stop()
            ambienceIsPrimed = false
            currentAmbienceId = nil
            // Parar el engine entero: libera recursos.
            if ambienceEngine.isRunning {
                ambienceEngine.stop()
            }
            return
        }

        fadeAmbienceVolume(to: 0, duration: Self.fadeOutDuration) { [weak self] in
            guard let self = self else { return }
            self.ambiencePlayerNode.stop()
            self.ambienceIsPrimed = false
            self.currentAmbienceId = nil
            // Parar el engine tras el fade-out.
            if self.ambienceEngine.isRunning {
                self.ambienceEngine.stop()
            }
        }
    }

    private func stopAmbienceImmediate() {
        ambienceFadeTimer?.invalidate()
        ambienceFadeTimer = nil
        ambienceMixer.outputVolume = 0
        ambiencePlayerNode.stop()
        ambienceIsPrimed = false
        currentAmbienceId = nil
        // Antes el engine quedaba corriendo en vacío (consumo de CPU/batería sin sonido).
        if ambienceEngine.isRunning {
            ambienceEngine.stop()
        }
    }

    // MARK: - Fade

    private func fadeAmbienceVolume(to target: Float,
                                    duration: TimeInterval,
                                    completion: (() -> Void)? = nil) {
        ambienceFadeTimer?.invalidate()

        let start = ambienceMixer.outputVolume
        let clamped = min(max(target, 0), 1)
        let startTime = Date()
        // 30 Hz alcanza para un fade de volumen (es inaudible la diferencia) y gasta la mitad.
        let stepInterval: TimeInterval = 1.0 / 30.0

        let timer = Timer(timeInterval: stepInterval, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            let elapsed = Date().timeIntervalSince(startTime)
            let raw = Float(min(elapsed / duration, 1.0))
            let eased = raw * raw * (3 - 2 * raw)  // smoothstep

            self.ambienceMixer.outputVolume = start + (clamped - start) * eased
            if raw >= 1.0 {
                t.invalidate()
                self.ambienceMixer.outputVolume = clamped
                completion?()
            }
        }
        timer.tolerance = 0.01
        RunLoop.main.add(timer, forMode: .common)
        ambienceFadeTimer = timer
    }


    func playSFX(_ effect: SFX) {
        guard let url = getURL(for: effect.filename) else { return }

        Task.detached(priority: .userInitiated) {
            try? await AudioPlatform.activateSession(mixWithOthers: true, ioBuffer: 0.04)

            await MainActor.run {
                do {
                    let player: AVAudioPlayer
                    if let cached = self.sfxPlayers[effect.filename] {
                        player = cached
                    } else {
                        player = try AVAudioPlayer(contentsOf: url)
                        player.prepareToPlay()
                        self.sfxPlayers[effect.filename] = player
                    }
                    
                    // Leer el volumen global (por defecto 0.8 si no existe)
                    let globalSFXVolume = UserDefaults.standard.object(forKey: "sfx_volume") as? Float ?? 0.8
                    
                    player.volume = effect.defaultVolume * globalSFXVolume
                    player.currentTime = 0
                    player.play()
                } catch {
                    print("Error SFX \(effect): \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Ecualizador/Volumen

    func getNoiseVolume(id: Int) -> Float {
        let key = "vol_noise_\(id)"
        if UserDefaults.standard.object(forKey: key) != nil {
            return UserDefaults.standard.float(forKey: key)
        }
        
        // Si es una canción desbloqueable, volumen por defecto
        if UnlockableSoundCatalog.all.contains(where: { $0.id == id }) {
            return 0.65
        }
        
        switch AmbientSound.from(id: id) {
        case .brown:  return 0.70
        case .pink:   return 0.60
        case .white:  return 0.40
        case .violet: return 0.50
        case .nature, .rain, .ocean, .classicalMusic, .fireplace:
            return Self.defaultAmbienceSliderVolume
        default: return 0.50
        }
    }

    func getFreqVolume(id: Int) -> Float {
        let key = "vol_freq_\(id)"
        if UserDefaults.standard.object(forKey: key) != nil {
            return UserDefaults.standard.float(forKey: key)
        }
        switch id {
        case 1: return 0.15
        case 2: return 0.20
        case 3: return 0.25
        case 4: return 0.30
        default: return 0.20
        }
    }

    func setNoiseVolume(id: Int, volume: Float) {
        UserDefaults.standard.set(volume, forKey: "vol_noise_\(id)")
        guard currentNoiseId == id else { return }

        // 🚀 FIX: un sonido es "file-based" si está en el enum Y tiene fileName,
        // O si es una canción desbloqueable del catálogo.
        let isUnlockable = UnlockableSoundCatalog.all.contains(where: { $0.id == id })
        let isFileBased = AmbientSound.from(id: id).isFileBased || isUnlockable

        if isFileBased {
            ambienceDesiredVolume = min(max(volume, 0), 1)
            if !isMuted && ambiencePlayerNode.isPlaying {
                fadeAmbienceVolume(to: ambienceDesiredVolume, duration: 0.15)
            }
        } else {
            binauralManager.setNoiseVolume(volume)
        }
    }

    func setFreqVolume(id: Int, volume: Float) {
        UserDefaults.standard.set(volume, forKey: "vol_freq_\(id)")
        guard currentFreqId == id else { return }
        binauralManager.setToneVolume(volume)
    }

    // MARK: - Ambiente (implementación del protocolo)

    func playBackground(noiseId: Int, freqId: Int) {
        // --- NUEVO: Sanitizar el ID ---
        let safeNoiseId = UnlockableSoundCatalog.sanitize(noiseId, wallet: SessionStore.shared.wallet)
        let isUnlockable = UnlockableSoundCatalog.all.contains(where: { $0.id == safeNoiseId })
        // -------------------------------

        // Prioridad: el cronómetro pisa la música de la tienda y la colección.
        stopShopBGM()
        stopOwnedBGM()
        
        let sound = AmbientSound.from(id: safeNoiseId) // <-- Usar safeNoiseId

        // 1) Ambiente basado en archivo o canción desbloqueable
        if sound.isFileBased || isUnlockable { // <-- Agregar isUnlockable
            playAmbience(soundId: safeNoiseId) // <-- Usar safeNoiseId
        } else {
            stopAmbience()
        }

        // 2) Binaural + ruido procedural
        let binauralNoiseId = (sound.isFileBased || isUnlockable) ? 0 : safeNoiseId // <-- Usar safeNoiseId
        let hasBinaural = freqId != 0
        let hasColorNoise = (1...4).contains(binauralNoiseId)

        if hasBinaural || hasColorNoise {
            binauralManager.play(
                noiseId: binauralNoiseId,
                brainwaveDifference: hasBinaural ? brainwaveDifference(for: freqId) : nil,
                noiseVolume: getNoiseVolume(id: safeNoiseId),
                toneVolume: hasBinaural ? getFreqVolume(id: freqId) : 0
            )
            if isMuted {
                binauralManager.applyMute(true)
            }
        } else {
            binauralManager.stop()
        }

        currentNoiseId = safeNoiseId // <-- Guardar safeNoiseId
        currentFreqId = freqId
    }

    /// Reanuda la reproducción si estaba pausada (ej: al volver del
    /// background después de una suspensión larga de iOS). No hace nada
    /// si no había nada sonando o si ya estaba reproduciendo.
    func resumeIfNeeded() {
        guard currentAmbienceId != nil else { return }

        // Si el engine quedó detenido por iOS tras una suspensión larga,
        // lo arrancamos de nuevo.
        if !ambienceEngine.isRunning {
            do {
                try ambienceEngine.start()
            } catch {
                print("Error reiniciando engine de ambience: \(error.localizedDescription)")
                return
            }
        }

        // Si el nodo quedó pausado, lo reanudamos.
        if !ambiencePlayerNode.isPlaying {
            guard startAmbiencePlayer() else { return }
        }

        // Reaplicamos el volumen deseado con un fade muy corto (0.3s).
        fadeAmbienceVolume(to: ambienceDesiredVolume, duration: 0.3)
    }

    func pauseBackground() {
        pauseAmbience()
        binauralManager.pause()
    }

    func stopBackground() {
        stopAmbience()
        binauralManager.stop()
        currentNoiseId = nil
        currentFreqId = nil
    }


    func stopBackgroundImmediate() {
        stopAmbienceImmediate()
        binauralManager.stopImmediate()
        currentNoiseId = nil
        currentFreqId = nil
    }

    // MARK: - Helpers

    private func getURL(for filename: String) -> URL? {
        for ext in ["m4a", "mp3", "wav"] {
            if let url = Bundle.main.url(forResource: filename, withExtension: ext) {
                return url
            }
        }
        return nil
    }

    private func brainwaveDifference(for id: Int) -> Float? {
        switch id {
        case 1: return 40   // Gamma  (~40 Hz)
        case 2: return 15   // Beta   (~15 Hz)
        case 3: return 10   // Alpha  (~10 Hz)
        case 4: return 6    // Theta  (~6 Hz)
        default: return nil
        }
    }
    
    // MARK: - Música de la Tienda (Premium)
    
    // MARK: - Gestión Central de BGM
    
    /// Detiene todas las músicas de fondo excepto la que se le pasa.
    private func stopAllBGM(except keep: BGMTrack? = nil) {
        for track in allBGM where track !== keep {
            track.stop()
            if activeBGM === track {
                activeBGM = nil
            }
        }
    }

    // MARK: - Tienda
    func playShopBGM() {
        guard !isTimerAudioPlaying else { return }
        stopAllBGM(except: shopBGM)
        shopBGM.play(.shop)
        activeBGM = shopBGM
    }
    
    func playOwnedBGM() {
        guard !isTimerAudioPlaying else { return }
        stopAllBGM(except: ownedBGM)
        ownedBGM.play(.owned)
        activeBGM = ownedBGM
    }
    
    func setShopBGMVolume(_ volume: Float) { shopBGM.setVolume(volume) }
    func stopShopBGM() { shopBGM.stop() }
    func pauseShopBGM() { shopBGM.pause() }
    func resumeShopBGM() {
        guard !isTimerAudioPlaying else { return }
        stopAllBGM(except: shopBGM)
        shopBGM.resume()
    }
    
    func setOwnedBGMVolume(_ volume: Float) { ownedBGM.setVolume(volume) }
    func stopOwnedBGM() { ownedBGM.stop() }
    func pauseOwnedBGM() { ownedBGM.pause() }
    func resumeOwnedBGM() {
        guard !isTimerAudioPlaying else { return }
        stopAllBGM(except: ownedBGM)
        ownedBGM.resume()
    }
    
    // MARK: - Mute

    /// Aplica el estado de mute a todo el audio.
    func applyMute(_ muted: Bool) {
        guard isMuted != muted else { return }
        isMuted = muted

        // 🚀 Propagar a TODOS los tracks (no solo al activo)
        for track in allBGM {
            track.isMuted = muted
            if muted {
                track.pause()
            } else {
                track.resume()
            }
        }

        if muted {
            ambienceFadeTimer?.invalidate()
            ambienceFadeTimer = nil
            ambienceMixer.outputVolume = 0
            binauralManager.applyMute(true)
        } else {
            if ambiencePlayerNode.isPlaying {
                ambienceMixer.outputVolume = ambienceDesiredVolume
            }
            binauralManager.applyMute(false)
        }
    }
}
