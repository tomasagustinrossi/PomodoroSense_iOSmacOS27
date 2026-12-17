import Testing
import Foundation
@testable import PomodoroSense

@Suite("Audio — assets del bundle")
struct AudioAssetsTests {

    private static let extensions = ["m4a", "mp3", "wav"]

    @Test("Todos los AmbientSound.selectable tienen archivo en el bundle")
    func allSelectableHaveFiles() {
        for sound in AmbientSound.selectable where sound.isFileBased {
            guard let fileName = sound.fileName else {
                Issue.record("AmbientSound.\(sound) no tiene fileName")
                continue
            }
            let found = Self.extensions.contains {
                Bundle.main.url(forResource: fileName, withExtension: $0) != nil
            }
            #expect(found, "Falta archivo '\(fileName)' para \(sound.displayName)")
        }
    }

    @Test("Todos los UnlockableSoundCatalog.allowed tienen archivo en el bundle")
    func allUnlockableHaveFiles() {
        for sound in UnlockableSoundCatalog.allowed {
            let fileName = sound.fileName
            let found = Self.extensions.contains {
                Bundle.main.url(forResource: fileName, withExtension: $0) != nil
            }
            #expect(found, "Falta archivo '\(fileName)' para \(sound.name)")
        }
    }
}
