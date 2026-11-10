//
//  ScrollWheelNavigationModifier.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 10/11/2026.
//


#if os(macOS)
import SwiftUI
import AppKit

struct ScrollWheelNavigationModifier: ViewModifier {
    var onBack: (() -> Void)?
    var onForward: (() -> Void)?
    
    func body(content: Content) -> some View {
        content
            .background(
                ScrollWheelNavigationView(onBack: onBack, onForward: onForward)
                    .allowsHitTesting(false)
            )
    }
}

private struct ScrollWheelNavigationView: NSViewRepresentable {
    var onBack: (() -> Void)?
    var onForward: (() -> Void)?
    
    func makeNSView(context: Context) -> NSView {
        let view = NavigationScrollView()
        view.onBack = onBack
        view.onForward = onForward
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {
        guard let v = nsView as? NavigationScrollView else { return }
        v.onBack = onBack
        v.onForward = onForward
    }
    
    private class NavigationScrollView: NSView {
        var onBack: (() -> Void)?
        var onForward: (() -> Void)?
        private var accumulatedDeltaX: CGFloat = 0
        private var resetTask: DispatchWorkItem?
        
        override func scrollWheel(with event: NSEvent) {
            accumulatedDeltaX += event.scrollingDeltaX
            resetTask?.cancel()
            
            let task = DispatchWorkItem { [weak self] in
                self?.accumulatedDeltaX = 0
            }
            resetTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: task)
            
            // Swipe hacia la izquierda (deltaX negativo) = volver
            if accumulatedDeltaX < -100 {
                accumulatedDeltaX = 0
                onBack?()
            }
            // Swipe hacia la derecha (deltaX positivo) = avanzar a Credits
            else if accumulatedDeltaX > 100 {
                accumulatedDeltaX = 0
                onForward?()
            }
        }
    }
}

extension View {
    /// Unifica los gestos de swipe horizontal en macOS.
    /// - `onBack`: swipe hacia la izquierda (deltaX negativo)
    /// - `onForward`: swipe hacia la derecha (deltaX positivo)
    func scrollWheelNavigation(
        onBack: (() -> Void)? = nil,
        onForward: (() -> Void)? = nil
    ) -> some View {
        self.modifier(ScrollWheelNavigationModifier(onBack: onBack, onForward: onForward))
    }
}
#endif