#if os(macOS)
import SwiftUI
import AppKit

struct ScrollWheelNavigationModifier: ViewModifier {
    var isEnabled: Bool
    var includeVertical: Bool
    var onBack: (() -> Void)?
    var onForward: (() -> Void)?
    
    @State private var monitor: Any?
    @State private var accumulatedDeltaX: CGFloat = 0
    @State private var accumulatedDeltaY: CGFloat = 0
    @State private var resetTask: DispatchWorkItem?
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                    guard isEnabled else { return event }
                    
                    accumulatedDeltaX += event.scrollingDeltaX
                    if includeVertical { accumulatedDeltaY += event.scrollingDeltaY }
                    
                    resetTask?.cancel()
                    let task = DispatchWorkItem {
                        accumulatedDeltaX = 0
                        accumulatedDeltaY = 0
                    }
                    resetTask = task
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: task)
                    
                    // Horizontal
                    if accumulatedDeltaX < -100 {
                        accumulatedDeltaX = 0
                        onBack?()
                        return nil
                    } else if accumulatedDeltaX > 100 {
                        accumulatedDeltaX = 0
                        onForward?()
                        return nil
                    }
                    
                    // Vertical (solo si está habilitado)
                    if includeVertical && abs(accumulatedDeltaY) > 100 {
                        accumulatedDeltaY = 0
                        // Rueda hacia arriba (deltaY > 0) o hacia abajo (deltaY < 0)
                        // Ambos disparan la misma acción para simplificar.
                        onBack?()
                        return nil
                    }
                    
                    return event
                }
            }
            .onDisappear {
                if let monitor = monitor {
                    NSEvent.removeMonitor(monitor)
                    self.monitor = nil
                }
            }
    }
}

extension View {
    func scrollWheelNavigation(
        isEnabled: Bool = true,
        includeVertical: Bool = false,
        onBack: (() -> Void)? = nil,
        onForward: (() -> Void)? = nil
    ) -> some View {
        self.modifier(ScrollWheelNavigationModifier(
            isEnabled: isEnabled,  
            includeVertical: includeVertical,
            onBack: onBack,
            onForward: onForward
        ))
    }
}
// 🚀 NUEVO: vertical-only, threshold alto (brusco)
struct ScrollWheelVerticalModifier: ViewModifier {
    var isEnabled: Bool
    var threshold: CGFloat
    var action: () -> Void
    
    @State private var monitor: Any?
    @State private var accumulatedDeltaY: CGFloat = 0
    @State private var resetTask: DispatchWorkItem?
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                    guard isEnabled else { return event }
                    
                    accumulatedDeltaY += event.scrollingDeltaY
                    resetTask?.cancel()
                    let task = DispatchWorkItem { accumulatedDeltaY = 0 }
                    resetTask = task
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: task)
                    
                    if abs(accumulatedDeltaY) > threshold {
                        accumulatedDeltaY = 0
                        action()
                        return nil
                    }
                    return event
                }
            }
            .onDisappear {
                if let monitor = monitor {
                    NSEvent.removeMonitor(monitor)
                    self.monitor = nil
                }
            }
    }
}

extension View {
    /// Scroll vertical brusco (threshold alto). No toca el horizontal.
    func scrollWheelVertical(
        isEnabled: Bool = true,
        threshold: CGFloat = 300,
        action: @escaping () -> Void
    ) -> some View {
        self.modifier(ScrollWheelVerticalModifier(
            isEnabled: isEnabled,
            threshold: threshold,
            action: action
        ))
    }
}
#endif
