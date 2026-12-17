//
//  TickDownSession.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import Foundation

struct TickDownSession: Codable, Identifiable, Hashable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date
    let plannedDuration: TimeInterval
    let elapsedDuration: TimeInterval
    let wasCompleted: Bool
    let stopReason: String
    var note: String?
    
    enum CodingKeys: String, CodingKey {
        case id, startedAt, endedAt, plannedDuration, elapsedDuration
        case wasCompleted, stopReason, note
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        endedAt = try c.decode(Date.self, forKey: .endedAt)
        plannedDuration = try c.decodeIfPresent(TimeInterval.self, forKey: .plannedDuration) ?? 0
        elapsedDuration = try c.decodeIfPresent(TimeInterval.self, forKey: .elapsedDuration) ?? 0
        wasCompleted = try c.decodeIfPresent(Bool.self, forKey: .wasCompleted) ?? false
        stopReason = try c.decodeIfPresent(String.self, forKey: .stopReason) ?? "unknown"
        note = try c.decodeIfPresent(String.self, forKey: .note)
    }
    
    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        plannedDuration: TimeInterval,
        elapsedDuration: TimeInterval,
        wasCompleted: Bool,
        stopReason: String,
        note: String? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDuration = plannedDuration
        self.elapsedDuration = elapsedDuration
        self.wasCompleted = wasCompleted
        self.stopReason = stopReason
        self.note = note
    }
}
