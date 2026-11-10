import AVFoundation
import Foundation

@MainActor
final class BGMTrack {
    private var player: AVAudioPlayer?
    private var fadingPlayers: [AVAudioPlayer] = []
    private var startTask: Task<Void, Never>?
    private(set) var currentTrack: BGM?
    
    let volumeKey: String
    let defaultVolume: Float
    
    init(volumeKey: String, defaultVolume: Float = 0.4) {
        self.volumeKey = volumeKey
        self.defaultVolume = defaultVolume
    }
    
    /// Reproduce una canción en loop. Si ya está sonando la misma, la reanuda si estaba pausada.
    func play(_ track: BGM) {
            if currentTrack == track, let p = player {
                if !p.isPlaying { p.play() }
                return
            }
            stopImmediate()
            currentTrack = track

            guard let url = Bundle.main.url(forResource: track.rawValue, withExtension: "mp3"),
                  let p = try? AVAudioPlayer(contentsOf: url) else { return }
            p.numberOfLoops = -1
            p.volume = 0
            player = p

            let volume = UserDefaults.standard.object(forKey: volumeKey) != nil
                ? UserDefaults.standard.float(forKey: volumeKey)
                : defaultVolume

            startTask = Task { [weak self] in
                try? await AudioPlatform.activateSession(mixWithOthers: true)
                guard !Task.isCancelled, let self, self.player === p else { return }
                p.play()
                p.setVolume(volume, fadeDuration: 1.5)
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
    
    func resume() {
        guard let p = player, !p.isPlaying else { return }
        p.play()
    }
    
    func setVolume(_ volume: Float) {
        // Fix punto 10: persistir el volumen
        UserDefaults.standard.set(volume, forKey: volumeKey)
        player?.setVolume(volume, fadeDuration: 0.1)
    }
}
