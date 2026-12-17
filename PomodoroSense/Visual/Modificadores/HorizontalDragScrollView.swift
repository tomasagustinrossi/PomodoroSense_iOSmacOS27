//
//  HorizontalDragScrollView.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/11/2026.
//


#if os(macOS)
import SwiftUI
import AppKit

struct HorizontalDragScrollView<Content: View>: NSViewRepresentable {
    @ViewBuilder var content: () -> Content
    
    func makeNSView(context: Context) -> NSScrollView {
        let sv = NSScrollView()
        sv.hasHorizontalScroller = false
        sv.hasVerticalScroller = false
        sv.drawsBackground = false
        sv.horizontalScrollElasticity = .allowed
        sv.verticalScrollElasticity = .none
        sv.scrollerStyle = .overlay
        
        let hosting = NSHostingView(rootView: content())
        hosting.sizingOptions = [.intrinsicContentSize]
        sv.documentView = hosting
        
        let pan = NSPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.buttonMask = 0x1
        sv.addGestureRecognizer(pan)
        
        context.coordinator.scrollView = sv
        return sv
    }
    
    func updateNSView(_ nsView: NSScrollView, context: Context) {
        if let hosting = nsView.documentView as? NSHostingView<Content> {
            hosting.rootView = content()
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator() }
    
    final class Coordinator: NSObject {
        var scrollView: NSScrollView?
        var startOffset: CGFloat = 0
        
        @objc func handlePan(_ g: NSPanGestureRecognizer) {
            guard let sv = scrollView, let doc = sv.documentView else { return }
            switch g.state {
            case .began:
                startOffset = sv.contentView.bounds.origin.x
            case .changed:
                let dx = g.translation(in: sv).x
                let maxX = max(0, doc.frame.width - sv.contentView.bounds.width)
                let x = max(0, min(maxX, startOffset - dx))
                sv.contentView.setBoundsOrigin(NSPoint(x: x, y: 0))
            default: break
            }
        }
    }
}
#endif