// En PomodoroSenseTests (nuevo archivo AudioAssetsTests.swift)
import Testing
import Foundation
@testable import PomodoroSense

@Suite("Audio — assets del bundle")
struct AudioAssetsTests {

    @Test("Todos los AmbientSound.selectable tienen archivo")
    func allSelectableHaveFiles() {
        for sound in AmbientSound.selectable where sound.isFileBased {
            guard let fileName = sound.fileName else {
                Issue.record("AmbientSound.\(sound) no tiene fileName")
                continue
            }
            let found = ["m4a", "mp3", "wav"].contains {
                Bundle.main.url(forResource: fileName, withExtension: $0) != nil
            }
            #expect(found, "Falta archivo '\(fileName)' para \(sound.displayName)")
        }
    }

    @Test("Todos los UnlockableSound.allowed tienen archivo")
    func allUnlockableHaveFiles() {
        for sound in UnlockableSoundCatalog.allowed {
            guard let fileName: String = sound.fileName as String? else { continue }
            let found = ["m4a", "mp3", "wav"].contains {
                Bundle.main.url(forResource: fileName, withExtension: $0) != nil
            }
            #expect(found, "Falta archivo '\(fileName)' para \(sound.name)")
        }
    }
}