import SwiftUI
import TideKit

// Skip trial: SwiftUI features SkipUI lacks, with an Android stand-in.
extension View {
    /// Same-width digits so times and heights line up. Android's Roboto has them by default.
    func tabularDigits() -> some View {
        #if os(Android)
        self
        #else
        monospacedDigit()
        #endif
    }
}

// MARK: - Symbols

/// SF Symbols aren't licensed for Android and SkipUI knows only some of them (the rest draw as a black
/// warning triangle), so on Android our symbols are drawn as shapes and characters.
struct Symbol: View {
    let name: String
    init(_ name: String) { self.name = name }

    var body: some View {
        #if os(Android)
        switch name {
        case "arrow.up": Text("↑").fontWeight(.bold)
        case "arrow.down": Text("↓").fontWeight(.bold)
        case "diamond.fill": Text("◆")
        case "dot.radiowaves.up.forward": Text("((·))")
        // Google Material Symbols (Apache 2.0) in Module.xcassets, tinted like the SF Symbol.
        case "water.waves": material("waves")
        case "thermometer.medium": material("thermostat")
        case "wind": material("air")
        case "checkmark.circle": material("check_circle")
        default: Image(systemName: name)
        }
        #else
        Image(systemName: name)
        #endif
    }

    #if os(Android)
    private func material(_ file: String) -> some View {
        Image("Material.\(file)", bundle: .module).renderingMode(.template).resizable().scaledToFit().frame(width: 20, height: 20)
    }
    #endif
}

#if os(Android)
/// Alert shape for Android: octagon = warning, triangle = advisory, square "i" = watch or statement,
/// filled in the alert color with a white mark and a dark outline, like the iOS symbol.
struct DrawnSeverityBadge: View {
    let severity: AlertSeverity
    let fill: Color

    var body: some View {
        ZStack {
            shape.fill(fill)
            shape.stroke(Color.primary, lineWidth: 1.5)
            Text(severity == .statement ? "i" : "!")
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(.white)
                .offset(y: severity == .advisory ? 1.5 : 0)
        }
        .frame(width: 15, height: 15)
    }

    private var shape: AnyShape {
        switch severity {
        case .warning: AnyShape(Octagon())
        case .advisory: AnyShape(Triangle())
        case .statement: AnyShape(RoundedRectangle(cornerRadius: 2))
        }
    }
}

struct Octagon: Shape {
    func path(in r: CGRect) -> Path {
        let c = min(r.width, r.height) * 0.2929  // corner cut of a regular octagon
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
#endif
