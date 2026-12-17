//
//  TickDownPreset.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import Foundation

struct TickDownPreset: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let duration: TimeInterval
}
