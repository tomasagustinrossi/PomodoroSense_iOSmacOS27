//
//  TickDownSavePresetPopup.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import SwiftUI

struct TickDownSavePresetPopup: View {
    @Binding var name: String
    var canSave: Bool
    var onSave: () -> Void
    var onDismiss: () -> Void
    var accentColor: Color
    var dimmedColor: Color
    var backgroundColor: Color
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        ZStack {
            HIGScrim { onDismiss() }
            
            VStack(spacing: 20) {
                Text("SAVE PRESET")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(3)
                    .foregroundColor(accentColor)
                
                TextField("Preset name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)
                    .tint(accentColor)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit { if canSave { onSave() } }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(accentColor.opacity(0.3), lineWidth: 1)
                    )
                
                HStack(spacing: 10) {
                    Button("CANCEL", action: onDismiss)
                        .foregroundColor(dimmedColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(dimmedColor.opacity(0.3), lineWidth: 1)
                        )
                    
                    Button("SAVE", action: onSave)
                        .foregroundColor(backgroundColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(accentColor))
                        .opacity(canSave && !name.trimmingCharacters(in: .whitespaces).isEmpty ? 1 : 0.4)
                        .disabled(!canSave || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .font(.system(size: 11, weight: .bold))
                .buttonStyle(.plain)
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.5), radius: 30)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { isFocused = true }
        }
    }
}
