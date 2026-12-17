import SwiftUI

struct NeonNavigationButton: View {
    enum ArrowDirection {
        case right, down, left, up
        var systemName: String {
            switch self {
            case .right: return "arrow.right"
            case .down:  return "arrow.down"
            case .left:  return "arrow.left"
            case .up:    return "arrow.up"
            }
        }
    }
    
    var label: String
    var direction: ArrowDirection = {
        #if os(iOS)
        return .down
        #else
        return .right
        #endif
    }()
    var action: () -> Void
    
    private let textColor = Color(red: 0.95, green: 0.77, blue: 0.62).opacity(0.5)
    
        var body: some View {
            Button(action: action) {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(2.5)
                        .foregroundColor(textColor)
                        .lineLimit(1)
                        .fixedSize()
                    
                    Image(systemName: direction.systemName)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(textColor)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
    }
}

// Compatibilidad con código existente
struct NeonFreeModeButton: View {
    typealias ArrowDirection = NeonNavigationButton.ArrowDirection
    var direction: ArrowDirection = {
        #if os(iOS)
        return .down
        #else
        return .right
        #endif
    }()
    var action: () -> Void
    var body: some View {
        NeonNavigationButton(label: "FREE MODE", direction: direction, action: action)
    }
}

struct NeonTickDownButton: View {
    typealias ArrowDirection = NeonNavigationButton.ArrowDirection
    var direction: ArrowDirection = {
        #if os(iOS)
        return .down
        #else
        return .right
        #endif
    }()
    var action: () -> Void
    var body: some View {
        NeonNavigationButton(label: "TICK DOWN", direction: direction, action: action)
    }
}

struct NeonCreditsButton: View {
    typealias ArrowDirection = NeonNavigationButton.ArrowDirection
    var direction: ArrowDirection = {
        #if os(iOS)
        return .down
        #else
        return .right
        #endif
    }()
    var action: () -> Void
    var body: some View {
        NeonNavigationButton(label: "CREDITS", direction: direction, action: action)
    }
}
