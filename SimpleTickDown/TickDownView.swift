//
//  TickDownView.swift
//  PomodoroSense
//

import SwiftUI
#if os(iOS)
import UIKit
#endif

struct TickDownView: View {
    @ObservedObject var viewModel: TickDownViewModel
    var onBack: () -> Void
    
    // MARK: - Popup unificado
    private enum Popup: Identifiable {
        case history
        case equalizer
        case presets
        case savePreset
        case note(TickDownSession)
        
        var id: String {
            switch self {
            case .history:    return "history"
            case .equalizer:  return "equalizer"
            case .presets:    return "presets"
            case .savePreset: return "savePreset"
            case .note(let s): return "note-\(s.id.uuidString)"
            }
        }
    }
    
    @State private var popup: Popup? = nil
    @State private var showDiscardConfirm = false
    @State private var presetNameDraft = ""
    @State private var activeField: TickDownField = .hours
    @FocusState private var isViewFocused: Bool
    @State private var draft = ""
    @FocusState private var focusedField: TickDownField?
    @State private var draftOwner: TickDownField?
    
    @Environment(\.scenePhase) private var scenePhase
    
    private var isAnyPopupOpen: Bool { popup != nil || showDiscardConfirm }
    
    private let workBackground = Color(red: 0.11, green: 0.12, blue: 0.13)
    private let workAccent = Color(red: 0.95, green: 0.77, blue: 0.62)
    private let textDimmedWork = Color(red: 0.95, green: 0.77, blue: 0.62).opacity(0.4)
    
    var body: some View {
        ZStack {
            workBackground
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    focusedField = nil
                }
            
            VStack(spacing: 0) {
                header
                Spacer(minLength: 20)
                
                switch viewModel.phase {
                case .setup:
                    setupContent
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                case .running:
                    runningContent
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                case .finished:
                    finishedContent
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                
                Spacer(minLength: 20)
                
                audioSection
                    .padding(.bottom, 16)
                
                switch viewModel.phase {
                case .setup:    bottomSetupBar
                case .running:  bottomRunningBar
                case .finished: EmptyView()
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 28)
        }
        .animation(HIGMotion.state, value: viewModel.phase)
        .overlay { popupOverlay }
        .onChange(of: focusedField) { _, newFocus in
            if let newFocus {
                activeField = newFocus
                draft = twoDigits(currentValue(for: newFocus))
                draftOwner = newFocus // 🚀 NUEVO
            } else {
                draftOwner = nil      // 🚀 NUEVO
            }
        }
        .onChange(of: viewModel.phase) { _, newPhase in
            if newPhase == .finished { Haptics.success() }
            #if os(macOS)
            DispatchQueue.main.async {
                if newPhase == .setup {
                    focusedField = activeField
                    draft = twoDigits(currentValue(for: activeField))
                } else if newPhase == .running {
                    focusedField = nil
                    isViewFocused = true
                }
            }
            #endif
        }
        .onChange(of: isAnyPopupOpen) { _, open in
            #if os(macOS)
            if open {
                focusedField = nil
            } else {
                DispatchQueue.main.async {
                    if viewModel.phase == .setup {
                        focusedField = activeField
                    } else {
                        isViewFocused = true
                    }
                }
            }
            #endif
        }
        #if os(macOS)
        .focusable(viewModel.phase != .setup)
        .focused($isViewFocused)
        .focusEffectDisabled()
        .onAppear {
            DispatchQueue.main.async {
                focusedField = activeField
                draft = twoDigits(currentValue(for: activeField))
            }
        }
        .onKeyPress(phases: .down) { press in handleKeyPress(press) }
        #endif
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
            if newPhase == .active {
                viewModel.refreshOnForeground()
                #if os(macOS)
                DispatchQueue.main.async { isViewFocused = true }
                #endif
                #if os(iOS)
                UIApplication.shared.isIdleTimerDisabled = viewModel.isRunning
                #endif
            }
        }
        #if os(iOS)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = viewModel.isRunning
        }
        .onChange(of: viewModel.isRunning) { _, running in
            Haptics.impact(running ? .medium : .soft, intensity: 0.85)
            UIApplication.shared.isIdleTimerDisabled = running
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        #endif
    }
    // MARK: - Header
    
    private var header: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(textDimmedWork)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Back")
            
            Spacer()
            
            Text("SIMPLE TICK DOWN")
                .font(.system(size: 12, weight: .semibold))
                .tracking(4)
                .foregroundColor(textDimmedWork)
                .accessibilityAddTraits(.isHeader)
            
            Spacer()
            
            Button {
                Haptics.impact(.light, intensity: 0.6)
                withAnimation(HIGMotion.state) { popup = .history }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(textDimmedWork)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Countdown history")
        }
    }
    
    // MARK: - Setup content (reloj tipo iPhone, adaptable)
    
    private var setupContent: some View {
        GeometryReader { geo in
            let availWidth = geo.size.width
            let totalSeparators: CGFloat = 40
            let columnWidth = max(56, min(90, (availWidth - totalSeparators) / 3))
            let numberFontSize = columnWidth * 0.72
            let chevronFontSize: CGFloat = max(12, min(16, columnWidth * 0.22))
            
            HStack(alignment: .center, spacing: 2) {
                timeColumn(.hours,   value: viewModel.hours,   columnWidth: columnWidth, numberSize: numberFontSize, chevronSize: chevronFontSize)
                separator(fontSize: numberFontSize)
                timeColumn(.minutes, value: viewModel.minutes, columnWidth: columnWidth, numberSize: numberFontSize, chevronSize: chevronFontSize)
                separator(fontSize: numberFontSize)
                timeColumn(.seconds, value: viewModel.seconds, columnWidth: columnWidth, numberSize: numberFontSize, chevronSize: chevronFontSize)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedField = nil }.fontWeight(.bold)
            }
        }
        #endif
    }
    
    private func separator(fontSize: CGFloat) -> some View {
        Text(":")
            .font(.system(size: fontSize, weight: .ultraLight, design: .default))
            .foregroundColor(.white.opacity(0.35))
            .offset(y: -4)
            .accessibilityHidden(true)   // 🚀 FIX #2: no leer ":" en voz alta
    }
    
    private func timeColumn(
        _ field: TickDownField,
        value: Int,
        columnWidth: CGFloat,
        numberSize: CGFloat,
        chevronSize: CGFloat
    ) -> some View {
        let isActive = (focusedField == field) || (focusedField == nil && activeField == field)
        
        return VStack(spacing: 2) {
            // ▲ Arriba
            Button(action: {}) {
                Image(systemName: "chevron.up")
                    .font(.system(size: chevronSize, weight: .bold))
                    .foregroundColor(isActive ? workAccent : textDimmedWork.opacity(0.45))
                    .frame(width: columnWidth, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ContinuousButtonStyle(
                isAtLimit: value >= field.maxValue,
                action: { step(field, by: 1) }
            ))
            .accessibilityHidden(true)
            
            // Número — siempre TextField, con foco nativo
            TextField("", text: fieldBinding(field))
                .textFieldStyle(.plain)
                .font(.system(size: numberSize, weight: .ultraLight, design: .default))
                .monospacedDigit()
                .foregroundColor(.white)
                .tint(workAccent)
                .multilineTextAlignment(.center)
                .frame(width: columnWidth)
                .contentShape(Rectangle())
                .focused($focusedField, equals: field)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .onSubmit { advance(from: field) }
                #if os(macOS)
                .onKeyPress(.upArrow)   { step(field, by: 1);  return .handled }
                .onKeyPress(.downArrow) { step(field, by: -1); return .handled }
                .onKeyPress(.escape)    { focusedField = nil; return .handled }
                #endif
                .accessibilityLabel(field.spokenName)
                .accessibilityValue("\(value)")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: step(field, by: 1)
                    case .decrement: step(field, by: -1)
                    @unknown default: break
                    }
                }
                // 🚀 FIX: Red de seguridad para que el clic siempre enfoque el campo
                .simultaneousGesture(TapGesture().onEnded {
                    if focusedField != field { focusedField = field }
                })
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(workAccent)
                        .frame(height: 1)
                        .opacity(isActive ? 1 : 0)
                        .scaleEffect(x: isActive ? 1 : 0.4)
                        .animation(HIGMotion.state, value: isActive)
                        .allowsHitTesting(false)
                }
            
            // ▼ Abajo
            Button(action: {}) {
                Image(systemName: "chevron.down")
                    .font(.system(size: chevronSize, weight: .bold))
                    .foregroundColor(isActive ? workAccent : textDimmedWork.opacity(0.45))
                    .frame(width: columnWidth, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ContinuousButtonStyle(
                isAtLimit: value <= 0,
                action: { step(field, by: -1) }
            ))
            .accessibilityHidden(true)
            
            Text(field.label)
                .font(.system(size: 9, weight: .bold))
                .tracking(2)
                .foregroundColor(textDimmedWork.opacity(isActive ? 1 : 0.55))
                .padding(.top, 2)
                .accessibilityHidden(true)
        }
    }
    
    // MARK: - Running content (círculo adaptable)
    
    private var runningContent: some View {
        ViewThatFits {
            runningCircle(size: 280)
            runningCircle(size: 240)
            runningCircle(size: 200)
            runningCircle(size: 160)
        }
    }
    
    
    private func runningCircle(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 2)
            
            Circle()
                .trim(from: 0, to: viewModel.progress)
                .stroke(style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .foregroundColor(workAccent)
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: viewModel.progress)
            
            VStack(spacing: 10) {
                Text(viewModel.isRunning ? "COUNTING DOWN" : "PAUSED")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(3)
                    .foregroundColor(workAccent)
                    .contentTransition(.opacity)
                    .animation(HIGMotion.state, value: viewModel.isRunning)
                
                Text(viewModel.formattedRemaining)
                    .font(.system(size: size * 0.2, weight: .ultraLight, design: .default))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(HIGMotion.numeric, value: viewModel.formattedRemaining)
                    .padding(.horizontal, 16)
            }
            // 🚀 FIX 7: Accesibilidad unificada
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(viewModel.isRunning ? "Pause" : "Resume")
            .accessibilityValue(viewModel.formattedRemaining)
            .accessibilityAddTraits(.isButton)
        }
        .frame(width: size, height: size)
        .scaleEffect(viewModel.isRunning ? 0.96 : 1.0) // 🚀 Misma animación que el Pomodoro
        .animation(HIGMotion.state, value: viewModel.isRunning)
        .contentShape(Circle())
        .onTapGesture {
            togglePause() // 🚀 Usa el helper
        }
    }
    
    private func currentValue(for field: TickDownField) -> Int {
        switch field {
        case .hours: return viewModel.hours
        case .minutes: return viewModel.minutes
        case .seconds: return viewModel.seconds
        }
    }
    
    private func togglePause() {
        // 🚀 FIX 2: Haptic centralizado
        Haptics.impact(viewModel.isRunning ? .soft : .medium, intensity: 0.85)
        viewModel.toggleTimer()
    }

    private func twoDigits(_ v: Int) -> String {
        String(format: "%02d", v)
    }

    private func step(_ field: TickDownField, by delta: Int) {
        Haptics.selection()
        viewModel.adjust(field, by: delta)
        if focusedField == field {
            draft = twoDigits(currentValue(for: field))
            draftOwner = field
        }
    }

    /// El binding que se adapta al foco: si tiene foco, muestra lo que escribe el usuario; si no, el valor actual.
    private func fieldBinding(_ field: TickDownField) -> Binding<String> {
        Binding(
            get: {
                (focusedField == field && draftOwner == field)
                    ? draft
                    : twoDigits(currentValue(for: field))
            },
            set: { new in
                guard focusedField == field else { return }
                let old = (draftOwner == field) ? draft : twoDigits(currentValue(for: field))
                let digits = applyTyping(old: old, new: new, max: field.maxValue)
                draftOwner = field
                draft = digits
                // 🚀 FIX: Actualizamos el ViewModel en vivo para que Enter nunca pierda el valor
                viewModel.set(field, to: Int(digits) ?? 0)
            }
        )
    }

    /// Simula el comportamiento de un campo de texto nativo:
    /// Si el campo está lleno (2 dígitos) y el usuario tipea, reemplaza el dígito en vez de agregar.
    private func applyTyping(old: String, new: String, max: Int) -> String {
        let oldDigits = Array(old.filter(\.isNumber))
        let newDigits = Array(new.filter(\.isNumber))
        var result: [Character]

        if newDigits.count <= 2 {
            result = newDigits
        } else if newDigits.count == oldDigits.count + 1 {
            // Se insertó un dígito: buscar dónde y reemplazar
            let p = (0..<newDigits.count).first { i in
                var t = newDigits; t.remove(at: i); return t == oldDigits
            } ?? (newDigits.count - 1)
            result = oldDigits
            result[min(p, result.count - 1)] = newDigits[p]
        } else {
            result = Array(newDigits.suffix(2))
        }

        let s = String(result)
        if let v = Int(s), v > max { return String(max) }
        return s
    }

    /// Enter (o Tab) desde un campo: avanza al siguiente, o arranca el timer si ya es el último.
    private func advance(from field: TickDownField) {
        // 🚀 FIX: Si el campo tiene foco, guardamos su draft actual
        if focusedField == field {
            viewModel.set(field, to: Int(draft) ?? 0)
        }
        
        guard let idx = TickDownField.allCases.firstIndex(of: field) else { return }
        if idx < TickDownField.allCases.count - 1 {
            let nextField = TickDownField.allCases[idx + 1]
            focusedField = nextField
            draft = twoDigits(currentValue(for: nextField))
            draftOwner = nextField
        } else {
            focusedField = nil
            if viewModel.canStart { viewModel.start() }
        }
    }
    
    
    // MARK: - Finished content
    
    private var finishedContent: some View {
        // 🚀 FIX #6: mismo ViewThatFits que runningContent
        ViewThatFits {
            finishedCircle(size: 280)
            finishedCircle(size: 240)
            finishedCircle(size: 200)
        }
    }
    
    private func finishedCircle(size: CGFloat) -> some View {
        VStack(spacing: size * 0.09) {
            ZStack {
                Circle()
                    .stroke(workAccent.opacity(0.25), lineWidth: 2)
                
                Circle()
                    .trim(from: 0, to: 1)
                    .stroke(style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .foregroundColor(workAccent)
                    .rotationEffect(.degrees(-90))
                
                VStack(spacing: size * 0.035) {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.14, weight: .bold))
                        .foregroundColor(workAccent)
                        .shadow(color: workAccent.opacity(0.5), radius: 12)
                    
                    Text("COMPLETED")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(4)
                        .foregroundColor(workAccent)
                    
                    if let session = viewModel.finishedSession {
                        // 🚀 FIX #3: elapsed usa `rounded()`, no `ceil()`
                        Text(session.elapsedDuration.tickDownElapsed)
                            .font(.system(size: 18, weight: .light, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
            }
            .frame(width: size, height: size)
            
            Button {
                withAnimation(HIGMotion.state) {
                    viewModel.dismissCompletion()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text("DONE")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(2)
                }
                .foregroundColor(workBackground)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(workAccent)
                .clipShape(Capsule())
                .shadow(color: workAccent.opacity(0.35), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Done, back to setup")
        }
    }
    
    // MARK: - Audio section
    
    private var audioSection: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("AUDIO")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(2)
                    .foregroundColor(textDimmedWork)
                Text(audioSummary)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer()
            Button {
                Haptics.selection()
                withAnimation(HIGMotion.overlay) { popup = .equalizer }
            } label: {
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(workAccent)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(workAccent.opacity(0.3), lineWidth: 1)
                    )
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Audio settings")
        }
    }
    
    private var audioSummary: String {
        let noise = AmbientSound.from(id: viewModel.noiseId).displayName
        let freq = BrainwaveFreq.from(backendId: viewModel.freqId).shortLabel
        if freq.isEmpty { return noise }
        return "\(freq) · \(noise)"
    }
    
    // MARK: - Bottom setup bar
    
    private var bottomSetupBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.selection()
                withAnimation(HIGMotion.overlay) { popup = .presets }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 11, weight: .bold))
                    Text("PRESETS")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.5)
                }
                .foregroundColor(textDimmedWork)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(textDimmedWork.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Presets")
            
            Button {
                Haptics.impact(.medium, intensity: 0.85)
                viewModel.start()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text("START")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(2)
                }
                .foregroundColor(workBackground)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(workAccent)
                .clipShape(Capsule())
                .shadow(color: workAccent.opacity(0.35), radius: 12, x: 0, y: 6)
            }
            .buttonStyle(.pressable)
            .disabled(!viewModel.canStart)
            .opacity(viewModel.canStart ? 1 : 0.4)
            .accessibilityLabel("Start countdown")
        }
    }
    
    // MARK: - Bottom running bar
    
    private var bottomRunningBar: some View {
        HStack(spacing: 16) {
            Button {
                Haptics.warning()
                showDiscardConfirm = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                    Text("DISCARD")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.5)
                }
                .foregroundColor(textDimmedWork)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(textDimmedWork.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Discard countdown")
            
            Button {
                togglePause()
            } label: {
                Image(systemName: viewModel.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(workBackground)
                    .frame(width: 64, height: 64)
                    .background(workAccent)
                    .clipShape(Circle())
                    .shadow(color: workAccent.opacity(0.35), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(viewModel.isRunning ? "Pause" : "Resume")
            
            Button {
                // 🚀 FIX #4: sin haptic acá, el onChange(of: phase) lo maneja
                viewModel.finishSession()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                    Text("FINISH")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.5)
                }
                .foregroundColor(workBackground)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(workAccent)
                )
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Finish countdown")
        }
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
    
    // MARK: - Overlay unificado
    
    @ViewBuilder
    private var popupOverlay: some View {
        switch popup {
        case .history:
            TickDownHistoryPopup(
                sessions: viewModel.sessions,
                onDelete: { viewModel.deleteSession(id: $0) },
                onClearAll: { viewModel.clearHistory() },
                onEditNote: { session in
                    withAnimation(HIGMotion.overlay) { popup = .note(session) }
                },
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground,
                onDismiss: { withAnimation(HIGMotion.state) { popup = nil } }
            )
            
        case .equalizer:
            ZStack {
                HIGScrim { withAnimation(HIGMotion.overlay) { popup = nil } }
                EqualizerSheetView(
                    initialNoiseId: viewModel.noiseId,
                    initialFreqId: viewModel.freqId,
                    accentColor: workAccent,
                    dimmedColor: textDimmedWork,
                    backgroundColor: workBackground,
                    onNoiseChanged: { viewModel.updateNoiseId($0) },
                    onFreqChanged: { viewModel.updateFreqId($0) },
                    onDismiss: { withAnimation(HIGMotion.overlay) { popup = nil } }
                )
                .frame(maxWidth: 460, maxHeight: 520)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
            
        case .presets:
            TickDownPresetsPopup(
                presets: viewModel.presets,
                onApply: { preset in
                    viewModel.applyPreset(preset)
                    withAnimation(HIGMotion.overlay) { popup = nil }
                    Haptics.success()
                },
                onDelete: { viewModel.deletePreset(id: $0) },
                onSaveCurrent: {
                    presetNameDraft = ""
                    withAnimation(HIGMotion.overlay) { popup = .savePreset }
                },
                canSaveCurrent: viewModel.canStart,
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground,
                onDismiss: { withAnimation(HIGMotion.overlay) { popup = nil } }
            )
            
        case .savePreset:
            TickDownSavePresetPopup(
                name: $presetNameDraft,
                canSave: viewModel.canStart,
                onSave: {
                    viewModel.saveCurrentAsPreset(name: presetNameDraft)
                    withAnimation(HIGMotion.overlay) { popup = .presets }
                    Haptics.success()
                },
                onDismiss: { withAnimation(HIGMotion.overlay) { popup = .presets } },
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground
            )
            
        case .note(let session):
            TickDownNotePopup(
                session: session,
                accentColor: workAccent,
                dimmedColor: textDimmedWork,
                backgroundColor: workBackground,
                onSave: { note in
                    viewModel.updateNote(for: session.id, note: note)
                    // 🚀 FIX #1: volver al historial
                    withAnimation(HIGMotion.overlay) { popup = .history }
                },
                onDismiss: {
                    // 🚀 FIX #1: volver al historial
                    withAnimation(HIGMotion.overlay) { popup = .history }
                }
            )
            
        case nil:
            EmptyView()
        }
    }
    
    // MARK: - Teclado (macOS)
#if os(macOS)
private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
    guard !isAnyPopupOpen else { return .ignored }
    
    // Timer corriendo
    if viewModel.phase == .running {
        if press.key == .space || press.key == .return {
            togglePause()
            return .handled
        }
        if press.key == .escape {
            showDiscardConfirm = true
            return .handled
        }
        return .ignored
    }
    
    // Setup sin foco: Enter enfoca el campo activo
    if viewModel.phase == .setup, focusedField == nil, press.key == .return {
        focusedField = activeField
        draft = twoDigits(currentValue(for: activeField))
        return .handled
    }
    
    return .ignored
}
#endif
}

// MARK: - Extensión de formato de tiempo

extension TimeInterval {
    /// Formato base "HH:MM:SS" o "MM:SS" según magnitud.
    private func tickDownClock(_ total: Int) -> String {
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%02d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }
    
    /// Tiempo **restante**: ceil, para que "15:00 → 14:59" no salte segundos.
    var tickDownRemaining: String {
        tickDownClock(max(0, Int(ceil(self))))
    }
    
    /// Tiempo **transcurrido**: rounded, para que "900.04s" se muestre como "15:00", no "15:01".
    var tickDownElapsed: String {
        tickDownClock(max(0, Int(rounded())))
    }
}
