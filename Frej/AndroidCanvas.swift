// Android stand-in for SwiftUI's Canvas, which Skip doesn't have. Only compiled by Package.swift.
//
// The renderer runs in Swift as on iOS, but GraphicsContext records what it draws into a flat list of numbers instead
// of drawing it. The list crosses to Kotlin as one Data blob, and DisplayListCanvas (Frej/Skip/DisplayListCanvas.kt)
// replays it onto a Compose Canvas. Only the parts of the Canvas API Frej uses are here.
//
// Paths drawn in a Canvas are built as a CanvasPath, which is SwiftUI's Path on iOS. Skip's Path can't be read back,
// so on Android CanvasPath records its elements itself.
#if os(Android)
import Foundation
import SwiftUI

// The opcodes shared with DisplayListCanvas.kt
private enum PathOp: Float {
    case move = 0, line, quadCurve, curve, close, ellipse, arc
}

private enum DrawOp: Float {
    case fill = 10, stroke, text
}

private enum ShadingOp: Float {
    case color = 0, conicGradient
}

struct CanvasPath {
    fileprivate(set) var elements: [Float] = []

    init() {
    }

    init(_ build: (inout CanvasPath) -> Void) {
        build(&self)
    }

    var isEmpty: Bool { elements.isEmpty }

    mutating func move(to p: CGPoint) {
        elements += [PathOp.move.rawValue, Float(p.x), Float(p.y)]
    }

    mutating func addLine(to p: CGPoint) {
        elements += [PathOp.line.rawValue, Float(p.x), Float(p.y)]
    }

    mutating func addQuadCurve(to p: CGPoint, control: CGPoint) {
        elements += [PathOp.quadCurve.rawValue, Float(control.x), Float(control.y), Float(p.x), Float(p.y)]
    }

    mutating func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint) {
        elements += [PathOp.curve.rawValue, Float(control1.x), Float(control1.y), Float(control2.x), Float(control2.y), Float(p.x), Float(p.y)]
    }

    mutating func closeSubpath() {
        elements.append(PathOp.close.rawValue)
    }

    mutating func addEllipse(in rect: CGRect) {
        elements += [PathOp.ellipse.rawValue, Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)]
    }

    mutating func addLines(_ points: [CGPoint]) {
        guard let first = points.first else { return }
        move(to: first)
        for p in points.dropFirst() {
            addLine(to: p)
        }
    }

    mutating func addPath(_ path: CanvasPath) {
        elements += path.elements
    }

    // Like CoreGraphics, draws a line to the start of the arc from the current point, if there is one. Angles grow
    // clockwise on screen, and `clockwise` is in CoreGraphics' flipped sense, so false sweeps towards larger angles.
    mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool) {
        var sweep = (endAngle.degrees - startAngle.degrees).truncatingRemainder(dividingBy: 360)
        if !clockwise && sweep < 0 {
            sweep += 360
        } else if clockwise && sweep > 0 {
            sweep -= 360
        }
        elements += [PathOp.arc.rawValue, Float(center.x), Float(center.y), Float(radius), Float(startAngle.degrees), Float(sweep)]
    }
}

final class DisplayList {
    fileprivate var items: [Float] = []

    var data: Data {
        items.withUnsafeBufferPointer { Data(buffer: $0) }
    }
}

struct GraphicsContext {
    enum Shading {
        case color(Color)
        case conicGradient(Gradient, center: CGPoint, angle: Angle)
    }

    var opacity: Double = 1
    fileprivate let list: DisplayList

    fileprivate init(list: DisplayList) {
        self.list = list
    }

    func fill(_ path: CanvasPath, with shading: Shading, style: FillStyle = FillStyle()) {
        guard !path.isEmpty else { return }
        list.items += [DrawOp.fill.rawValue, style.isEOFilled ? 1 : 0]
        append(shading)
        append(path)
    }

    func stroke(_ path: CanvasPath, with shading: Shading, style: StrokeStyle) {
        guard !path.isEmpty else { return }
        list.items.append(DrawOp.stroke.rawValue)
        append(shading)
        list.items += [Float(style.lineWidth), Float(style.lineCap.rawValue), Float(style.lineJoin.rawValue), Float(style.miterLimit), Float(style.dash.count)]
        list.items += style.dash.map { Float($0) }
        list.items.append(Float(style.dashPhase))
        append(path)
    }

    func stroke(_ path: CanvasPath, with shading: Shading, lineWidth: CGFloat = 1) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }

    // Text in the system font, centered on a point. SwiftUI's Canvas resolves a Text view instead, but a Text can't be
    // taken apart again for its string, font and color.
    func drawText(_ string: String, fontSize: CGFloat, color: Color, centeredAt center: CGPoint) {
        let units = Array(string.utf16)
        list.items += [DrawOp.text.rawValue, Float(center.x), Float(center.y), Float(fontSize)]
        append(rgba: RGBA(color))
        list.items.append(Float(units.count))
        list.items += units.map { Float($0) }
    }

    private func append(rgba: RGBA) {
        list.items += [Float(rgba.red), Float(rgba.green), Float(rgba.blue), Float(rgba.alpha * opacity)]
    }

    private func append(_ shading: Shading) {
        switch shading {
        case .color(let color):
            list.items.append(ShadingOp.color.rawValue)
            append(rgba: RGBA(color))
        case .conicGradient(let gradient, let center, let angle):
            list.items += [ShadingOp.conicGradient.rawValue, Float(center.x), Float(center.y), Float(angle.degrees), Float(gradient.stops.count)]
            for stop in gradient.stops {
                append(rgba: RGBA(stop.color))
                list.items.append(Float(stop.location))
            }
        }
    }

    private func append(_ path: CanvasPath) {
        list.items.append(Float(path.elements.count))
        list.items += path.elements
    }
}

struct Canvas: View {
    let renderer: (inout GraphicsContext, CGSize) -> Void

    init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {
        self.renderer = renderer
    }

    var body: some View {
        GeometryReader { geometry in
            let list = DisplayList()
            var context = GraphicsContext(list: list)
            let _ = renderer(&context, geometry.size)
            let data = list.data
            ComposeView {
                DisplayListComposer(commands: data)
            }
        }
    }
}
#endif

#if SKIP
/// Transpiled to Kotlin by Skip, so it can call DisplayListCanvas in DisplayListCanvas.kt.
struct DisplayListComposer: ContentComposer {
    let commands: Data

    init(commands: Data) {
        self.commands = commands
    }

    @Composable func Compose(context: ComposeContext) {
        DisplayListCanvas(commands: commands.kotlin(nocopy: true), modifier: context.modifier)
    }
}
#endif
