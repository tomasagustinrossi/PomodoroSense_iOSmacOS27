import Foundation

struct UnlockableSound: Identifiable, Hashable {
    let id: Int
    let name: String
    let fileName: String
    let requiredTier: CurrencyTier? // <-- Ahora es opcional (nil = gratis)
    
    var fileExists: Bool {
        ["m4a", "mp3", "wav"].contains { Bundle.main.url(forResource: fileName, withExtension: $0) != nil }
    }
}

enum SoundPolicy {
    static let maxSongsPerTier = 1
}

enum UnlockableSoundCatalog {
    static let all: [UnlockableSound] = [
        // Ejemplo de canción gratis: requiredTier: nil
        UnlockableSound(id: 100, name: "ENTER FLOW STATE", fileName: "tier_bronze_theme", requiredTier: .bronze),
        UnlockableSound(id: 101, name: "SYNTHWAVE 1988", fileName: "tier_silver_theme", requiredTier: .silver),
        UnlockableSound(id: 102, name: "AWESOME MIX VOL.1-2",   fileName: "tier_gold_theme",   requiredTier: .gold),
    ]
    
    static let allowed: [UnlockableSound] = {
        var count: [CurrencyTier: Int] = [:]
        return all.filter { s in
            guard let tier = s.requiredTier else { return true } // Si es gratis, siempre pasa
            let n = count[tier, default: 0]
            guard n < SoundPolicy.maxSongsPerTier else { return false }
            count[tier] = n + 1
            return true
        }
    }()
    
    private static let existingIDs: Set<Int> = Set(allowed.filter(\.fileExists).map(\.id))
    
    /// Chequeo de seguridad (solo en Debug) para evitar colisiones de IDs.
    #if DEBUG
    static let validateIDs: Void = {
        let catalogIds = all.map(\.id)
        if Set(catalogIds).count != catalogIds.count {
            print("⚠️ [Catálogo] Hay IDs duplicados en UnlockableSoundCatalog.all")
        }
        
        let enumIds = AmbientSound.allCases.map(\.rawValue)
        let overlap = Set(catalogIds).intersection(enumIds)
        if !overlap.isEmpty {
            print("⚠️ [Catálogo] IDs de canciones chocan con AmbientSound: \(overlap)")
        }
    }()
    #endif
    
    /// Devuelve el ID seguro. Si está bloqueado o falta el archivo, devuelve 0.
    static func sanitize(_ id: Int, wallet: CurrencyWallet) -> Int {
        guard let s = all.first(where: { $0.id == id }) else { return id } // No es una canción
        
        guard existingIDs.contains(id) else { return 0 } // No existe el archivo
        
        if let tier = s.requiredTier {
            return wallet.isUnlocked(tier) ? id : 0
        }
        return id
    }
    
    static func available(for wallet: CurrencyWallet) -> [UnlockableSound] {
        allowed.filter { sanitize($0.id, wallet: wallet) == $0.id }
    }
}
