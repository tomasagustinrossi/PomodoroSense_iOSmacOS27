import Foundation

struct FreeModeSession: Codable, Identifiable, Hashable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date
    let duration: TimeInterval // <-- NUEVO: Guardamos el tiempo exacto del cronómetro
    var note: String?

    enum CodingKeys: String, CodingKey {
        case id, startedAt, endedAt, duration, note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id         = try c.decode(UUID.self, forKey: .id)
        startedAt  = try c.decode(Date.self, forKey: .startedAt)
        endedAt    = try c.decode(Date.self, forKey: .endedAt)
        note       = try c.decodeIfPresent(String.self, forKey: .note)
        
        // Retrocompatibilidad: si la sesión se guardó antes de este fix,
        // calculamos la duración aproximada con las fechas.
        duration   = try c.decodeIfPresent(TimeInterval.self, forKey: .duration)
                     ?? max(0, endedAt.timeIntervalSince(startedAt))
    }

    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        duration: TimeInterval,
        note: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.note = note
    }
}
