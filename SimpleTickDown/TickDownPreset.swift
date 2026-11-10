import Foundation

struct TickDownPreset: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let duration: TimeInterval
}