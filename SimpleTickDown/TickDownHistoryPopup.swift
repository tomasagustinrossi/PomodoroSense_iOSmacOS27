//
//  TickDownHistoryPopup.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import SwiftUI

struct TickDownHistoryPopup: View {
    let sessions: [TickDownSession]
    var onDelete: ((UUID) -> Void)? = nil
    var onClearAll: (() -> Void)? = nil
    var onEditNote: ((TickDownSession) -> Void)? = nil
    
    var accentColor: Color
    var dimmedColor: Color
    var backgroundColor: Color
    var onDismiss: () -> Void
    
    @State private var showClearConfirm = false
    
    var body: some View {
        ZStack {
            HIGScrim { onDismiss() }
            
            VStack(spacing: 0) {
                header
                Divider().background(dimmedColor.opacity(0.15))
                
                if sessions.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(sessions) { session in
                                sessionRow(session)
                                Divider().background(dimmedColor.opacity(0.08))
                            }
                        }
                    }
                    .frame(maxHeight: 400)
                }
                
                if !sessions.isEmpty { footer }
            }
            .frame(maxWidth: 400)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(backgroundColor)
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.08), lineWidth: 1))
            )
            .shadow(color: .black.opacity(0.5), radius: 40, x: 0, y: 20)
        }
        .confirmationDialog("Clear all?", isPresented: $showClearConfirm) {
            Button("Clear All", role: .destructive) { onClearAll?() }
            Button("Cancel", role: .cancel) {}
        }
    }
    
    private var header: some View {
        HStack {
            Text("COUNTDOWN HISTORY")
                .font(.system(size: 13, weight: .bold)).tracking(3)
                .foregroundColor(accentColor)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22)).foregroundColor(dimmedColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 16)
    }
    
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "hourglass")
                .font(.system(size: 36, weight: .light))
                .foregroundColor(dimmedColor.opacity(0.5))
            Text("No countdowns yet")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(dimmedColor)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
    
    private func sessionRow(_ session: TickDownSession) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(formatDuration(session.elapsedDuration))
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .monospacedDigit().foregroundColor(.white)
                    
                    Text(session.wasCompleted ? "DONE" : "PARTIAL")
                        .font(.system(size: 8, weight: .heavy)).tracking(1.5)
                        .foregroundColor(session.wasCompleted ? accentColor : .orange)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(
                            Capsule().fill(
                                (session.wasCompleted ? accentColor : Color.orange).opacity(0.15)
                            )
                        )
                }
                
                // 🚀 Info extra: qué era la cuenta atrás y cuándo se cortó
                Text("Planned: \(formatDuration(session.plannedDuration))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(dimmedColor.opacity(0.8))
                
                Text(formatDateRange(session))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(dimmedColor)
                
                if let note = session.note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 11))
                        .foregroundColor(dimmedColor.opacity(0.85))
                        .lineLimit(2)
                        .padding(.top, 2)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                Button { onEditNote?(session) } label: {
                    Image(systemName: session.note == nil ? "note.text.badge.plus" : "note.text")
                        .font(.system(size: 13))
                        .foregroundColor(session.note == nil ? dimmedColor.opacity(0.5) : accentColor.opacity(0.85))
                        .contentShape(Rectangle().inset(by: -6))
                }
                .buttonStyle(.plain)
                Button { onDelete?(session.id) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(dimmedColor.opacity(0.5))
                        .contentShape(Rectangle().inset(by: -6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
    }
    
    private var footer: some View {
        VStack(spacing: 0) {
            Divider().background(dimmedColor.opacity(0.15))
            HStack {
                Text("\(sessions.count) session\(sessions.count == 1 ? "" : "s")")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.5).foregroundColor(dimmedColor)
                Spacer()
                Button("CLEAR") { showClearConfirm = true }
                    .font(.system(size: 10, weight: .bold)).tracking(1.5)
                    .foregroundColor(.red.opacity(0.75))
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
        }
    }
    
    private func formatDuration(_ d: TimeInterval) -> String {
        let total = Int(d)
        let days = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if days > 0 { return "\(days)d \(h)h \(m)m" }
        if h > 0 { return "\(h)h \(m)m \(s)s" }
        return "\(m)m \(s)s"
    }
    
    private func formatDateRange(_ session: TickDownSession) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yy · HH:mm"
        return "\(f.string(from: session.startedAt)) → \(f.string(from: session.endedAt))"
    }
}
