import Foundation
import SwiftUI

/// Minimal SVG path-data ("d" attribute) parser producing a SwiftUI `Path`.
/// Supports M/m L/l H/h V/v C/c S/s Q/q Z/z with implicit command repeats.
enum SVGPath {
    /// Splits a parsed path back into its individual subpaths (each `M`/`m`
    /// starts a new one). Used to isolate a single closed contour — e.g. the
    /// outer silhouette of a line-icon that's built from two nested contours —
    /// so it can be filled solid without the fill-rule ambiguity of the
    /// combined shape.
    static func subpaths(from d: String) -> [Path] {
        let combined = path(from: d)
        var result: [Path] = []
        var current = Path()
        combined.forEach { element in
            switch element {
            case .move(let p):
                if !current.isEmpty { result.append(current) }
                current = Path()
                current.move(to: p)
            case .line(let p):
                current.addLine(to: p)
            case .quadCurve(let p, let c):
                current.addQuadCurve(to: p, control: c)
            case .curve(let p, let c1, let c2):
                current.addCurve(to: p, control1: c1, control2: c2)
            case .closeSubpath:
                current.closeSubpath()
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    static func path(from d: String) -> Path {
        var path = Path()
        let scanner = Scanner(string: d)
        scanner.charactersToBeSkipped = nil

        let separators = CharacterSet(charactersIn: " \t\n\r,")
        let commandChars = CharacterSet(charactersIn: "MmLlHhVvCcSsQqZz")

        func skipSeparators() {
            while scanner.currentIndex < d.endIndex,
                  let scalar = d[scanner.currentIndex].unicodeScalars.first,
                  separators.contains(scalar) {
                scanner.currentIndex = d.index(after: scanner.currentIndex)
            }
        }
        func peekCommand() -> Character? {
            skipSeparators()
            guard scanner.currentIndex < d.endIndex else { return nil }
            let ch = d[scanner.currentIndex]
            guard let scalar = ch.unicodeScalars.first, commandChars.contains(scalar) else { return nil }
            return ch
        }
        func number() -> CGFloat? {
            skipSeparators()
            guard let v = scanner.scanDouble() else { return nil }
            return CGFloat(v)
        }
        func point() -> CGPoint? {
            guard let x = number(), let y = number() else { return nil }
            return CGPoint(x: x, y: y)
        }

        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var command: Character = " "

        while true {
            if let c = peekCommand() {
                scanner.currentIndex = d.index(after: scanner.currentIndex)
                command = c
            } else {
                skipSeparators()
                if scanner.currentIndex >= d.endIndex { break }
            }

            switch command {
            case "M":
                guard let p = point() else { return path }
                current = p; subpathStart = p
                path.move(to: p)
                command = "L"
            case "m":
                guard let dp = point() else { return path }
                current = CGPoint(x: current.x + dp.x, y: current.y + dp.y)
                subpathStart = current
                path.move(to: current)
                command = "l"
            case "L":
                guard let p = point() else { return path }
                current = p
                path.addLine(to: p)
                lastCubicControl = nil
            case "l":
                guard let dp = point() else { return path }
                current = CGPoint(x: current.x + dp.x, y: current.y + dp.y)
                path.addLine(to: current)
                lastCubicControl = nil
            case "H":
                guard let x = number() else { return path }
                current = CGPoint(x: x, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
            case "h":
                guard let dx = number() else { return path }
                current = CGPoint(x: current.x + dx, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
            case "V":
                guard let y = number() else { return path }
                current = CGPoint(x: current.x, y: y)
                path.addLine(to: current)
                lastCubicControl = nil
            case "v":
                guard let dy = number() else { return path }
                current = CGPoint(x: current.x, y: current.y + dy)
                path.addLine(to: current)
                lastCubicControl = nil
            case "C":
                guard let c1 = point(), let c2 = point(), let p = point() else { return path }
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p; lastCubicControl = c2
            case "c":
                guard let d1 = point(), let d2 = point(), let dp = point() else { return path }
                let c1 = CGPoint(x: current.x + d1.x, y: current.y + d1.y)
                let c2 = CGPoint(x: current.x + d2.x, y: current.y + d2.y)
                let p = CGPoint(x: current.x + dp.x, y: current.y + dp.y)
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p; lastCubicControl = c2
            case "S":
                guard let c2 = point(), let p = point() else { return path }
                let c1 = lastCubicControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p; lastCubicControl = c2
            case "s":
                guard let d2 = point(), let dp = point() else { return path }
                let c2 = CGPoint(x: current.x + d2.x, y: current.y + d2.y)
                let p = CGPoint(x: current.x + dp.x, y: current.y + dp.y)
                let c1 = lastCubicControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p; lastCubicControl = c2
            case "Q":
                guard let c = point(), let p = point() else { return path }
                path.addQuadCurve(to: p, control: c)
                current = p; lastCubicControl = nil
            case "q":
                guard let dc = point(), let dp = point() else { return path }
                let c = CGPoint(x: current.x + dc.x, y: current.y + dc.y)
                let p = CGPoint(x: current.x + dp.x, y: current.y + dp.y)
                path.addQuadCurve(to: p, control: c)
                current = p; lastCubicControl = nil
            case "Z", "z":
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
            default:
                return path
            }
        }
        return path
    }
}
