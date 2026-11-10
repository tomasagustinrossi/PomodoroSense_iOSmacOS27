import AVFoundation
import Foundation

@MainActor
final class BGMTrack {
    private var player: AVAudioPlayer?
    private var currentFilename: String?
    let volumeKey: String
    let defaultVolume: Float
    
    init(volumeKey: String, defaultVolume: Float = 0.4) {
        self.volumeKey = volumeKey
        self.defaultVolume = defaultVolume
    }
    
    /// Reproduce una canción en loop. Si ya está sonando la misma, no hace nada.
    func play(filename: String) {
        if currentFilename == filename && player != nil { return }
        
        stopImmediate()
        currentFilename = filename
        
        guard let url = Bundle.main.url(forResource: filename, withExtension: "mp3") else {
            print("⚠️ BGM no encontrada en el bundle: \(filename).mp3")
            return
        }
        
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            
            let savedVolume = UserDefaults.standard.object(forKey: volumeKey) as? Float ?? defaultVolume
            player?.volume = 0
            
            Task { try? await AudioPlatform.activateSession(mixWithOthers: true) }
            
            player?.play()
            player?.setVolume(savedVolume, fadeDuration: 1.5)
        } catch {
            print("❌ Error reproduciendo BGM \(filename): \(error)")
        }
    }
    
    /// Fade-out suave y destrucción del player.
    func stop() {
        guard let p = player else { return }
        p.setVolume(0, fadeDuration: 1.5)
        
        player = nil
        currentFilename = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            p.stop()
        }
    }
    
    /// Corta de inmediato (útil al cambiar de pestaña o canción rápido).
    func stopImmediate() {
        player?.stop()
        player = nil
        currentFilename = nil
    }
    
    func pause() {
        player?.pause()
    }
    
    func resume() {
        if player == nil, let name = currentFilename {
            play(filename: name)
        } else {
            player?.play()
        }
    }
    
    func setVolume(_ volume: Float) {
        player?.setVolume(volume, fadeDuration: 0.1)
    }
}