//
//  TickDownView.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


import SwiftUI

struct TickDownView: View {
    @ObservedObject var viewModel: TickDownViewModel
    var onBack: () -> Void
    
    @State private var showHistory = false
    @State private var showDiscardConfirm = false
    @State private var showEqualizer = false
    @State private var noteSession: TickDownSession? = nil
    @Environment(\.scenePhase) private var scenePhase
    
    private var isAnyPopupOpen: Bool {
        showHistory || showDiscardConfirm || showEqualizer || noteSession != nil
    }
    
    private let workBackground = Color(red: 0.11, green: 0.12, blue: 0.13)
    private let workAccent = Color(red: 0.95, green: 0.77, blue: 0.62)
    private let textDimmedWork = Color(red: 0.95, green: 0.77, blue: 0.62).opacity(0.4)
    
    var body: some View {
        ZStack {
            workBackground.ignoresSafeArea()
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        header
                        Spacer(minLength: 24)
                        countdownDisplay
                        Spacer(minLength: 24)
                        if viewModel.isSetupMode {
                            setupFields
                        } else {
                            controls
                        }
                        Spacer(minLength: 24)
                        audioSection
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
                    .frame(minHeight: geo.size.height)
                }
            }
        }
        .overlay { historyOverlay }
        .overlay { equalizerOverlay }
        .overlay { noteOverlay }
        .confirmationDialog(
            "Discard this countdown?",
            isPresented: $showDiscardConfirm,
            titleVisibility: .visible
        ) {
            Button("Discard", role: .destructive) { viewModel.discardSession() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("The countdown won't be saved to your history.")
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { viewModel.restartTickerIfNeeded() }
        }
    }
    
    private var header: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(textDimmedWork)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.pressable)
            Spacer()
            Text("SIMPLE TICK DOWN")
                .font(.system(size: 12, weight: .semibold))
                .tracking(4)
                .foregroundColor(textDimmedWork)
            Spacer()
            Button {
                Haptics.impact(.light, intensity: 0.6)
                withAnimation(HIGMotion.state) { showHistory = true }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(textDimmedWork)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.pressable)
        }
    }
    
    private var countdownDisplay: some View {
        VStack(spacing: 16) {
            Text(viewModel.isSetupMode ? viewModel.formattedSetup : viewModel.formattedRemaining)
                .font(.system(size: 72, weight: .ultraLight))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(.numericText(countsDown: true))
                .animation(HIGMotion.numeric, value: viewModel.formattedRemaining)
            
            Text(statusLabel)
                .font(.system(size: 11, weight: .bold))
                .tracking(3)
                .foregroundColor(workAccent)
        }
    }
    
    private var statusLabel: String {
        if viewModel.isSetupMode { return "READY" }
        if viewModel.isRunning { return "COUNTING DOWN" }
        return "PAUSED"
    }
    
    private var setupFields: some View {
        VStack(spacing: 10) {
            ForEach(TickDownField.allCases, id: \.self) { field in
                setupRow(field)
            }
            Button(action: {
                Haptics.impact(.medium, intensity: 0.85)
                viewModel.start()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill").font(.system(size: 14, weight: .bold))
                    Text("START").font(.system(size: 12, weight: .bold)).tracking(2)
                }
                .foregroundColor(workBackground)
                .padding(.horizontal, 32).padding(.vertical, 14)
                .background(workAccent).clipShape(Capsule())
            }
            .buttonStyle(.pressable)
            .disabled(!viewModel.canStart)
            .opacity(viewModel.canStart ? 1 : 0.4)
            .padding(.top, 8)
        }
        .padding(.horizontal, 20)
    }
    
    private func setupRow(_ field: TickDownField) -> some View {
        let value: Int = {
            switch field {
            case .days: return viewModel.days
            case .hours: return viewModel.hours
            case .minutes: return viewModel.minutes
            case .seconds: return viewModel.seconds
            }
        }()
        return HStack {
            Text(field.label)
                .font(.system(size: 11, weight: .semibold))
                .tracking(2)
                .foregroundColor(textDimmedWork)
            Spacer()
            HStack(spacing: 12) {
                Button {
                    Haptics.selection()
                    viewModel.adjust(field, by: -1)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(workAccent)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(value <= 0)
                
                Text(String(format: "%02d", value))
                    .font(.system(size: 20, weight: .light, design: .monospaced))
                    .monospacedDigit().foregroundColor(.white)
                    .frame(width: 50, alignment: .center)
                
                Button {
                    Haptics.selection()
                    viewModel.adjust(field, by: 1)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(workAccent)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(value >= field.maxValue)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.03)))
    }
    
    private var controls: some View {
        VStack(spacing: 20) {
            Button(action: { viewModel.toggleTimer() }) {
                Image(systemName: viewModel.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 28, weight: .black))
                    .foregroundColor(workBackground)
                    .frame(width: 80, height: 80)
                    .background(workAccent)
                    .clipShape(Circle())
                    .shadow(color: workAccent.opacity(0.3), radius: 15, x: 0, y: 8)
            }
            .buttonStyle(.pressable)
            
            HStack(spacing: 16) {
                Button(action: {
                    Haptics.warning()
                    showDiscardConfirm = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                        Text("DISCARD").font(.system(size: 11, weight: .bold)).tracking(1.5)
                    }
                    .foregroundColor(textDimmedWork)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(textDimmedWork.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.pressable)
                
                Button(action: {
                    if viewModel.finishSession() != nil { Haptics.success() }
                    else { Haptics.impact(.soft, intensity: 0.6) }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                        Text("FINISH").font(.system(size: 11, weight: .bold)).tracking(1.5)
                    }
                    .foregroundColor(workBackground)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(workAccent))
                }
                .buttonStyle(.pressable)
            }
        }
    }
    
    private var audioSection: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("AUDIO")
                    .font(.system(size: 10, weight: .bold)).tracking(2)
                    .foregroundColor(textDimmedWork)
                Text(audioSummary)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer()
            Button {
                Haptics.selection()
                withAnimation(HIGMotion.overlay) { showEqualizer = true }
            } label: {
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(workAccent)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8).stroke(workAccent.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.pressable)
        }
    }
    
    private var audioSummary: String {
        let noise = AmbientSound.from(id: viewModel.noiseId).displayName
        let freq: String
        switch viewModel.freqId {
        case 1: freq = "40 HZ"
        case 2: freq = "15 HZ"
        case 3: freq = "10 HZ"
        case 4: freq = "6 HZ"
        default: freq = ""
        }
        if freq.isEmpty { return noise }
        return "\(freq) · \(noise)"
    }
    
    @ViewBuilder private var historyOverlay: some View {
        if showHistory {
            TickDownHistoryPopup(
                sessions: viewModel.sessions,
                onDelete: { viewModel.deleteSession(id: $0) },
                onClearAll: { viewModel.clearHistory() },
                onEditNote: { noteSession = $0 },
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground,
                onDismiss: { withAnimation(HIGMotion.state) { showHistory = false } }
            )
        }
    }
    
    @ViewBuilder private var equalizerOverlay: some View {
        if showEqualizer {
            ZStack {
                HIGScrim { withAnimation(HIGMotion.overlay) { showEqualizer = false } }
                EqualizerSheetView(
                    initialNoiseId: viewModel.noiseId,
                    initialFreqId: viewModel.freqId,
                    accentColor: workAccent,
                    dimmedColor: textDimmedWork,
                    backgroundColor: workBackground,
                    onNoiseChanged: { viewModel.updateNoiseId($0) },
                    onFreqChanged: { viewModel.updateFreqId($0) },
                    onDismiss: { withAnimation(HIGMotion.overlay) { showEqualizer = false } }
                )
                .frame(maxWidth: 460, maxHeight: 520)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
    }
    
    @ViewBuilder private var noteOverlay: some View {
        if let session = noteSession {
            TickDownNotePopup(
                session: session,
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground,
                onSave: { note in
                    viewModel.updateNote(for: session.id, note: note)
                    withAnimation(HIGMotion.overlay) { noteSession = nil }
                },
                onDismiss: { withAnimation(HIGMotion.overlay) { noteSession = nil } }
            )
        }
    }
}