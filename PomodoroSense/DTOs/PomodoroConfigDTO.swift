//
//  PomodoroConfigDTO.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 06/10/2026.
//


import Foundation

// Único contrato para la base de datos local y la memoria de la UI
struct PomodoroConfigDTO: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var focus: Int
    var breakTime: Int
    var sessions: Int
    var audio: AudioConfigDTO

    enum CodingKeys: String, CodingKey {
        case id, name, focus
        case breakTime = "break"
        case sessions, audio
    }
}

struct AudioConfigDTO: Codable, Equatable {
    var presetId: Int
    var noiseId: Int
    var freqId: Int
}

extension PomodoroConfigDTO {
    /// Devuelve una copia segura de la configuración, sanitizando el `noiseId`.
    func sanitized() -> Self {
        var copy = self
        copy.audio.noiseId = UnlockableSoundCatalog.sanitize(
            self.audio.noiseId,
            wallet: SessionStore.shared.wallet
        )
        return copy
    }
}
