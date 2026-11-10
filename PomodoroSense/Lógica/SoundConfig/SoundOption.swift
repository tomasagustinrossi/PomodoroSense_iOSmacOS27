//
//  SoundOption.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 10/11/2026.
//


import Foundation

enum SoundOption: Identifiable, Hashable {
    case base(AmbientSound)
    case unlockable(UnlockableSound)
    
    var id: Int {
        switch self {
        case .base(let s): return s.rawValue
        case .unlockable(let s): return s.id
        }
    }
    
    var name: String {
        switch self {
        case .base(let s): return s.displayName
        case .unlockable(let s): return s.name
        }
    }
    
    var shortName: String {
        switch self {
        case .base(let s): return s.shortName
        case .unlockable(let s): return s.name
        }
    }
    
    var tier: CurrencyTier? {
        switch self {
        case .base: return nil
        case .unlockable(let s): return s.requiredTier
        }
    }
    
    /// Devuelve TODOS los sonidos disponibles para el usuario actual.
    static func allAvailable(for wallet: CurrencyWallet) -> [SoundOption] {
        let bases = AmbientSound.selectable.map { SoundOption.base($0) }
        let unlocks = UnlockableSoundCatalog.available(for: wallet).map { SoundOption.unlockable($0) }
        return bases + unlocks
    }
    
    /// Sanitiza un ID y devuelve el ID seguro (0 si no está disponible).
    static func sanitize(id: Int, wallet: CurrencyWallet) -> Int {
        // Si es un sonido base, siempre es válido
        if AmbientSound(rawValue: id) != nil { return id }
        // Si es una canción, verificar con el catálogo
        return UnlockableSoundCatalog.sanitize(id, wallet: wallet)
    }
}
