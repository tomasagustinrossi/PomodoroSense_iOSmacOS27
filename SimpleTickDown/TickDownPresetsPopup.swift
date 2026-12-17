//
//  TickDownPresetsPopup.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import SwiftUI

struct TickDownPresetsPopup: View {
    let presets: [TickDownPreset]
    var onApply: (TickDownPreset) -> Void
    var onDelete: (UUID) -> Void
    var onSaveCurrent: () -> Void
    var canSaveCurrent: Bool
    
    var accentColor: Color
    var dimmedColor: Color
    var backgroundColor: Color
    var onDismiss: () -> Void
    
    var body: some View {
        ZStack {
            HIGScrim { onDismiss() }
            
            VStack(spacing: 0) {
                header
                Divider().background(dimmedColor.opacity(0.15))
                
                if presets.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(presets) { preset in
                                presetRow(preset)
                                Divider().background(dimmedColor.opacity(0.08))
                            }
                        }
                    }
                    .frame(maxHeight: 340)
                }
                
                saveCurrentButton
            }
            .frame(maxWidth: 380)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.5), radius: 40, x: 0, y: 20)
        }
    }
    
    private var header: some View {
        HStack {
            Text("PRESETS")
                .font(.system(size: 13, weight: .bold))
                .tracking(3)
                .foregroundColor(accentColor)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(dimmedColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 16)
    }
    
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "list.bullet")
                .font(.system(size: 36, weight: .light))
                .foregroundColor(dimmedColor.opacity(0.5))
            Text("No presets yet")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(dimmedColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
    
    private func presetRow(_ preset: TickDownPreset) -> some View {
        Button {
            onApply(preset)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                        .font(.system(size: 13, weight: .bold))
                        .tracking(1.2)
                        .foregroundColor(.white)
                    Text(formatDuration(preset.duration))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(dimmedColor)
                }
                Spacer()
                Button {
                    Haptics.warning()
                    onDelete(preset.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(dimmedColor.opacity(0.5))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private var saveCurrentButton: some View {
        VStack(spacing: 0) {
            Divider().background(dimmedColor.opacity(0.15))
            Button(action: onSaveCurrent) {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 13, weight: .semibold))
                    Text("SAVE CURRENT AS PRESET")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.5)
                }
                .foregroundColor(canSaveCurrent ? accentColor : dimmedColor.opacity(0.5))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canSaveCurrent)
        }
    }
    
    private func formatDuration(_ d: TimeInterval) -> String {
        let total = Int(d)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%02d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
}
