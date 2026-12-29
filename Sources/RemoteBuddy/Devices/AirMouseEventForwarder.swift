import CoreGraphics
import Foundation

struct AirMouseState: Sendable {
    enum Action: Equatable, Sendable {
        case move(CGPoint)
        case leftDown(CGPoint)
        case leftDrag(CGPoint)
        case leftUp(CGPoint)
        case scroll(Int32)
    }

    private(set) var leftButtonPressed = false

    static func clampedPoint(
        current: CGPoint,
        deltaX: Int8,
        deltaY: Int8,
        displays: [CGRect]
    ) -> CGPoint {
        let candidate = CGPoint(
            x: current.x + CGFloat(deltaX),
            y: current.y + CGFloat(deltaY)
        )
        guard !displays.isEmpty else { return candidate }
        if displays.contains(where: { $0.contains(candidate) }) {
            return candidate
        }
        var bestPoint = candidate
        var bestDistance = CGFloat.greatestFiniteMagnitude
        for rect in displays where rect.width > 0 && rect.height > 0 {
            let maxX = max(rect.minX, rect.maxX - 1)
            let maxY = max(rect.minY, rect.maxY - 1)
            let clamped = CGPoint(
                x: min(max(candidate.x, rect.minX), maxX),
                y: min(max(candidate.y, rect.minY), maxY)
            )
            let dx = clamped.x - candidate.x
            let dy = clamped.y - candidate.y
            let distance = dx * dx + dy * dy
            if distance < bestDistance {
                bestDistance = distance
                bestPoint = clamped
            }
        }
        return bestPoint
    }

    mutating func actions(
        for report: G10SProBTProtocol.MouseReport,
        currentLocation: CGPoint,
        displays: [CGRect]
    ) -> [Action] {
        var result: [Action] = []
        let hasDelta = report.deltaX != 0 || report.deltaY != 0
        let target = hasDelta
            ? Self.clampedPoint(current: currentLocation, deltaX: report.deltaX, deltaY: report.deltaY, displays: displays)
            : currentLocation
        let nextLeftPressed = report.leftButtonPressed

        if nextLeftPressed && !leftButtonPressed {
            leftButtonPressed = true
            result.append(.leftDown(target))
        } else if !nextLeftPressed && leftButtonPressed {
            leftButtonPressed = false
            result.append(.leftUp(target))
        } else if hasDelta {
            result.append(nextLeftPressed ? .leftDrag(target) : .move(target))
        }

        if report.wheel != 0 {
            result.append(.scroll(Int32(report.wheel)))
        }
        return result
    }

    mutating func releaseActions(currentLocation: CGPoint) -> [Action] {
        guard leftButtonPressed else { return [] }
        leftButtonPressed = false
        return [.leftUp(currentLocation)]
    }
}

@MainActor
final class AirMouseEventForwarder {
    private var state = AirMouseState()

    var hasPressedButtons: Bool { state.leftButtonPressed }

    func process(report: G10SProBTProtocol.MouseReport) {
        let current = CGEvent(source: nil)?.location ?? .zero
        let displays = Self.activeDisplayBounds()
        let actions = state.actions(for: report, currentLocation: current, displays: displays)
        post(actions)
    }

    func releaseAllButtons() {
        guard state.leftButtonPressed else { return }
        let current = CGEvent(source: nil)?.location ?? .zero
        let actions = state.releaseActions(currentLocation: current)
        post(actions)
    }

    private func post(_ actions: [AirMouseState.Action]) {
        guard !actions.isEmpty else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        for action in actions {
            let event: CGEvent?
            switch action {
            case let .move(point):
                event = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)
            case let .leftDown(point):
                event = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            case let .leftDrag(point):
                event = CGEvent(mouseEventSource: source, mouseType: .leftMouseDragged, mouseCursorPosition: point, mouseButton: .left)
            case let .leftUp(point):
                event = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
            case let .scroll(delta):
                event = CGEvent(scrollWheelEvent2Source: source, units: .line, wheelCount: 1, wheel1: delta, wheel2: 0, wheel3: 0)
            }
            guard let event else { continue }
            event.setIntegerValueField(.eventSourceUserData, value: KeyboardInjector.syntheticEventMarker)
            event.post(tap: .cghidEventTap)
        }
    }

    private static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        guard count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }
}
