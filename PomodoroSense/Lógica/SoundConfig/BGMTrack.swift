import AVFoundation
import Foundation

@MainActor
final class BGMTrack {
    private var player: AVAudioPlayer?
    private var fadingPlayers: [AVAudioPlayer] = []
    private var startTask: Task<Void, Never>?
    private(set) var currentTrack: BGM?
    
    var isMuted: Bool = false
    
    let volumeKey: String
    let defaultVolume: Float
    
    init(volumeKey: String, defaultVolume: Float = 0.4) {
        self.volumeKey = volumeKey
        self.defaultVolume = defaultVolume
    }
    
    /// Reproduce una canción en loop. Si ya está sonando la misma, la reanuda si estaba pausada.
    func play(_ track: BGM) {
            if currentTrack == track, let p = player {
                if !p.isPlaying && !isMuted { p.play() }   // 🚀 respeta mute
                return
            }

            stopImmediate()
            currentTrack = track

            guard let url = Bundle.main.url(forResource: track.rawValue, withExtension: "mp3"),
                  let p = try? AVAudioPlayer(contentsOf: url) else {
                #if DEBUG
                print("⚠️ BGM no encontrada: \(track.rawValue).mp3")
                #endif
                return
            }

            p.numberOfLoops = -1
            let savedVolume = UserDefaults.standard.object(forKey: volumeKey) != nil
                ? UserDefaults.standard.float(forKey: volumeKey)
                : defaultVolume
            p.volume = isMuted ? 0 : savedVolume   // 🚀 si está muteado, arranca en 0
            player = p

            startTask = Task { [weak self] in
                try? await AudioPlatform.activateSession(mixWithOthers: true)
                guard !Task.isCancelled, let self, self.player === p else { return }
                if !self.isMuted {                 // 🚀 solo reproduce si NO está muteado
                    p.play()
                    p.setVolume(savedVolume, fadeDuration: 1.5)
                }
            }
        }

        func resume() {
            guard !isMuted, let p = player, !p.isPlaying else { return }  // 🚀 respeta mute
            let savedVolume = UserDefaults.standard.object(forKey: volumeKey) != nil
                ? UserDefaults.standard.float(forKey: volumeKey)
                : defaultVolume
            p.play()
            if p.volume == 0 {
                p.setVolume(savedVolume, fadeDuration: 0.3)
            }
        }
    
    /// Fade-out suave y destrucción del player.
    func stop() {
            startTask?.cancel()
            startTask = nil
            guard let p = player else { return }
            p.setVolume(0, fadeDuration: 1.5)
            fadingPlayers.append(p)
            player = nil
            currentTrack = nil
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(1.5))
                p.stop()
                self?.fadingPlayers.removeAll { $0 === p }
            }
        }
    
    /// Corta de inmediato (mata también el fade-out en curso).
    func stopImmediate() {
            startTask?.cancel()
            startTask = nil
            player?.stop()
            player = nil
            fadingPlayers.forEach { $0.stop() }
            fadingPlayers.removeAll()
            currentTrack = nil
        }
    
    func pause() {
        player?.pause()
    }
    
    func setVolume(_ volume: Float) {
        // Fix punto 10: persistir el volumen
        UserDefaults.standard.set(volume, forKey: volumeKey)
        player?.setVolume(volume, fadeDuration: 0.1)
    }
}
