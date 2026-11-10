//
//  TickDownNotePopup.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import SwiftUI

struct TickDownNotePopup: View {
    let session: TickDownSession
    var accentColor: Color
    var dimmedColor: Color
    var backgroundColor: Color
    var onSave: (String?) -> Void
    var onDismiss: () -> Void
    
    @State private var text: String
    @FocusState private var isFocused: Bool
    
    init(
        session: TickDownSession,
        accentColor: Color,
        dimmedColor: Color,
        backgroundColor: Color,
        onSave: @escaping (String?) -> Void,
        onDismiss: @escaping () -> Void
   