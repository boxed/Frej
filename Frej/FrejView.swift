import SwiftUI
#if canImport(CoreLocation)
import CoreLocation
#endif
#if canImport(Combine)
import Combine
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if os(Android)
import SkipFuse
#else
// Paths drawn in a Canvas. On Android this is a stand-in that can be sent to Compose, see AndroidCanvas.swift.
typealias CanvasPath = Path
#endif

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private let sun_ray_density = 0.6
private let star_density = 0.3
// Rain and snow drop rays per degree in the heaviest precipitation; lighter precipitation spaces them out a little
private let rain_density = 0.6
private let fog_density = 1.27
private let circle_inner_diameter = 3.7
private let cloud_ray_density = 0.20
private let cloud_diameter = 3.0
private let cloud_diameter2 = 2.98
private let cloud_wiggle_size = 1.02
// The first cloud circle of an hour is half a circle spacing in from its start, so the circles are centered on the hour
private let cloud_offset = 0.5 / cloud_ray_density
private let bolt_diameter = 3.1
private let bolt_diameter2 = 3.7
// Days of forecast that can be paged through
private let forecast_days = 6
// Screens at least this wide relative to their height (like an unfolded phone) show two days side by side
private let two_day_min_aspect_ratio = 0.75

let dark_cloud_color = Color(#colorLiteral(red: 0.3568909366, green: 0.3843440824, blue: 0.4227784864, alpha: 1))
let dark_cloud_border_offset = 0.05

let snow_color = Color(#colorLiteral(red: 1, green: 1, blue: 1, alpha: 1))
let lightning_color = Color(#colorLiteral(red: 0.9607843161, green: 0.908961656, blue: 0.6438163823, alpha: 1))
let dial_gray = Color(white: 0.35)
let fog_color = Color(#colorLiteral(red: 0.579559949, green: 0.579559949, blue: 0.579559949, alpha: 0.7122568295))

let cold = #colorLiteral(red: 0.308781036, green: 0.6557458493, blue: 1, alpha: 1)
let coldish = #colorLiteral(red: 0.4745098054, green: 0.8392156959, blue: 0.9764705896, alpha: 1)
let hot = #colorLiteral(red: 0.8078431487, green: 0.02745098062, blue: 0.3333333433, alpha: 1)
let warm = #colorLiteral(red: 0.9372549057, green: 0.7610096826, blue: 0.4300234694, alpha: 1)
let warmer = #colorLiteral(red: 0.9372549057, green: 0.5117781247, blue: 0.1694676863, alpha: 1)
let nice = #colorLiteral(red: 1, green: 1, blue: 1, alpha: 1)


let generator = RandomNumberGeneratorWithSeed(seed: 8927686396)
let star_field_random_numbers = (0...500).map {_ in Double(generator.next()) / Double(UInt64.max)}
let star_field_random_numbers2 = (0...500).map {_ in Double(generator.next()) / Double(UInt64.max)}


func clockPathInner(path: inout Path, bounds: CGRect, progress: TimeInterval, extraSize: CGFloat = 1) {
    let pi = Double.pi
    let position: Double
    position = pi - (2*pi * progress)
    let size = bounds.height / 2
    let x = bounds.midX + CGFloat(sin(position)) * size * extraSize
    let y = bounds.midY + CGFloat(cos(position)) * size * extraSize
    path.move(
        to: CGPoint(
            x: bounds.midX,
            y: bounds.midY
        )
    )
    path.addLine(to: CGPoint(x: x, y: y))
}

func clockPath(now: Date, bounds: CGRect, progress: Double, extraSize: CGFloat) -> Path {
    Path { path in
        clockPathInner(path: &path, bounds: bounds, progress: progress, extraSize: extraSize)
    }
}

struct ClockDial: Shape {
    var now: Date;
    var progress: Double
    var extraSize: CGFloat
    
    func path(in rect: CGRect) -> Path {
        let now: Date = Date();
        return clockPath(now: now, bounds: rect, progress: progress, extraSize: extraSize)
    }
}

extension BinaryInteger {
    var degreesToRadians: CGFloat { CGFloat(self) * .pi / 180 }
}

extension FloatingPoint {
    var degreesToRadians: Self { self * .pi / 180 }
    var radiansToDegrees: Self { self * 180 / .pi }
}


let wiggle_c_set: Set = [
    1, 3, 6, 7,
]


enum RaySelection {
    case all, first, last, inner
}

struct Rays: Shape {
    let a: CGFloat
    let b: CGFloat
    let ray_density: Double
    var wiggle_a: Bool = false
    var wiggle_b: Bool = false
    var wiggle_c: Bool = false
    var start_degree = 0.0
    var end_degree = 360.0
    var wiggle_size = 1.01
    // Draw only some of the rays, so the edges of a section can get a different color
    var selection: RaySelection = .all

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let degrees = end_degree - start_degree

        let number_of_rays = Int(Double(degrees) * ray_density)

        if number_of_rays < 0 {
            return p
        }

        for i in 0..<number_of_rays {
            switch selection {
            case .all: break
            case .first: if i != 0 { continue }
            case .last: if i != number_of_rays - 1 { continue }
            case .inner: if i == 0 || i == number_of_rays - 1 { continue }
            }
            let degree = start_degree + CGFloat(i) / ray_density
            var size_a : CGFloat = rect.height/a
            var size_b : CGFloat = rect.height/b
            if wiggle_a && i % 2 == 0 {
                size_a *= wiggle_size
            }
            if wiggle_b && i % 2 == 1 {
                size_b *= wiggle_size
            }
            if wiggle_c && wiggle_c_set.contains(i) {
                size_b *= wiggle_size
            }
            let radians = .pi - degree.degreesToRadians
            let x = sin(radians) * size_a + rect.width / 2
            let y = cos(radians) * size_a + rect.height / 2
            let x2 = sin(radians) * size_b + rect.width / 2
            let y2 = cos(radians) * size_b + rect.height / 2
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x2, y: y2))
        }
        return p
    }
}

struct ColoredRays: View {
    let a: CGFloat
    let b: CGFloat
    let ray_density: Double
    var wiggle_a: Bool = false
    var wiggle_b: Bool = false
    var start_degree = 0.0
    var end_degree = 360.0
    var wiggle_size = 1.01

    // Three colors: before (start edge), center, after (end edge)
    var colorBefore: Color = .yellow
    var colorCenter: Color = .yellow
    var colorAfter: Color = .yellow

    // Three line widths: before (start edge), center, after (end edge)
    var lineWidthBefore: CGFloat = 1
    var lineWidthCenter: CGFloat = 1
    var lineWidthAfter: CGFloat = 1
    var lineCap: CGLineCap = .butt

    // Opacity multiplier for the ray at a given degree
    var rayOpacity: (Double) -> Double = { _ in 1 }

    // Dash pattern, and the dash phase for the ray with a given index
    var dash: [CGFloat] = []
    var dashPhase: (Int) -> CGFloat = { _ in 0 }

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let degrees = end_degree - start_degree
            let number_of_rays = Int(Double(degrees) * ray_density)

            if number_of_rays <= 0 { return }

            let before = RGBA(colorBefore)
            let center = RGBA(colorCenter)
            let after = RGBA(colorAfter)

            for i in 0..<number_of_rays {
                let degree = start_degree + CGFloat(i) / ray_density
                let opacity = rayOpacity(degree)
                if opacity <= 0 { continue }
                var size_a: CGFloat = rect.height / a
                var size_b: CGFloat = rect.height / b
                if wiggle_a && i % 2 == 0 {
                    size_a *= wiggle_size
                }
                if wiggle_b && i % 2 == 1 {
                    size_b *= wiggle_size
                }
                let radians = CGFloat.pi - degree.degreesToRadians
                let x = sin(radians) * size_a + rect.width / 2
                let y = cos(radians) * size_a + rect.height / 2
                let x2 = sin(radians) * size_b + rect.width / 2
                let y2 = cos(radians) * size_b + rect.height / 2

                // Calculate color and line width based on position (0 = start, 0.5 = center, 1 = end)
                let progress = Double(i) / Double(max(1, number_of_rays - 1))
                let color: Color
                let lineWidth: CGFloat
                if progress < 0.5 {
                    // Blend from before to center
                    let ratio = progress * 2
                    color = before.blended(with: center, ratio: ratio)
                    lineWidth = lineWidthBefore + (lineWidthCenter - lineWidthBefore) * CGFloat(ratio)
                } else {
                    // Blend from center to after
                    let ratio = (progress - 0.5) * 2
                    color = center.blended(with: after, ratio: ratio)
                    lineWidth = lineWidthCenter + (lineWidthAfter - lineWidthCenter) * CGFloat(ratio)
                }

                var path = CanvasPath()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x2, y: y2))

                context.stroke(path, with: .color(color.opacity(opacity)), style: StrokeStyle(lineWidth: lineWidth, lineCap: lineCap, dash: dash, dashPhase: dashPhase(i)))
            }
        }
    }
}

// Whether rain and snow fall, set from the user's settings. Off by default, so the widget and tests draw still drops.
// Spelled out rather than with @Entry, which Skip doesn't have.
private struct AnimatePrecipitationKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var animatePrecipitation: Bool {
        get { self[AnimatePrecipitationKey.self] }
        set { self[AnimatePrecipitationKey.self] = newValue }
    }
}

// Rain or snow falling from the cloud towards the dial, as evenly spaced rays of drops. Rain drops are small teardrops
// in drizzle and grow into long tapered streaks in heavy rain; snowflakes are round and grow with the snowfall. All the
// drops go into one path that is filled once, so drawing them individually stays cheap.
struct Precipitation: View {
    let a: CGFloat
    let b: CGFloat
    let ray_density: Double
    var start_degree = 0.0
    var end_degree = 360.0
    var wiggle_size = 1.01
    var snow = false

    // Heaviness at the start edge, center, and end edge, blended in between
    var heavinessBefore: Double = 0
    var heavinessCenter: Double = 0
    var heavinessAfter: Double = 0

    // Seed for the drop offsets along each ray
    var seed = 0

    func heaviness(at degree: Double) -> Double {
        let progress = (degree - start_degree) / (end_degree - start_degree)
        if progress < 0.5 {
            return heavinessBefore + (heavinessCenter - heavinessBefore) * progress * 2
        }
        return heavinessCenter + (heavinessAfter - heavinessCenter) * (progress - 0.5) * 2
    }

    @Environment(\.animatePrecipitation) var animate
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let paused = !animate || reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { timeline in
            // Seconds since a recent fixed point, small enough to keep full precision
            let time = paused ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            Canvas { context, size in
                draw(context: context, size: size, time: time)
            }
        }
    }

    // Degrees between rays at a given degree
    func raySpacing(at degree: Double) -> Double {
        1 / (ray_density * dropDensityScale(heaviness: heaviness(at: degree)))
    }

    // Where the rays go: spaced by the local density, with half a space before the first and after the last, stretched
    // a little to fit the section exactly. Then the neighboring section's rays continue at the same spacing across the
    // edge, instead of sometimes ending up right next to each other and drawing a line.
    func rayDegrees() -> [Double] {
        var degrees: [Double] = []
        var extents: [Double] = []
        var degree = start_degree + raySpacing(at: start_degree) / 2
        while degree < end_degree {
            let spacing = raySpacing(at: degree)
            degrees.append(degree)
            extents.append(degree + spacing / 2)
            degree += spacing
        }
        guard let last = extents.last else { return [] }
        // Drop the last ray if the rest fit the section better
        if extents.count > 1 && abs(extents[extents.count - 2] - end_degree) < abs(last - end_degree) {
            degrees.removeLast()
            extents.removeLast()
        }
        let stretch = (end_degree - start_degree) / (extents.last! - start_degree)
        return degrees.map { start_degree + ($0 - start_degree) * stretch }
    }

    func draw(context: GraphicsContext, size: CGSize, time: Double) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let scale = size.height / 350
        var path = CanvasPath()
        for (ray, degree) in rayDegrees().enumerated() {
            let heaviness = heaviness(at: degree)
            var outer = size.height / a
            var inner = size.height / b
            if ray % 2 == 0 {
                outer *= wiggle_size
            } else {
                inner *= wiggle_size
            }

            // u points inwards along the ray, the direction the drops fall, and v across it
            let radians = CGFloat.pi - degree.degreesToRadians
            let u = CGPoint(x: -sin(radians), y: -cos(radians))
            let v = CGPoint(x: -u.y, y: u.x)
            func point(_ distance: CGFloat, _ across: CGFloat = 0) -> CGPoint {
                CGPoint(
                    x: center.x + u.x * (distance - outer) + v.x * across,
                    y: center.y + u.y * (distance - outer) + v.y * across
                )
            }

            let rayLength = outer - inner

            if snow {
                // Flakes scattered along the ray at random, the way snow drifts
                let diameter = snowFlakeDiameter(heaviness: heaviness, dialHeight: size.height)
                let period = diameter + snowFlakeGap(heaviness: heaviness, dialHeight: size.height)
                // Flakes drift down slowly, weaving from side to side as they fall, each ray out of step with the others
                let fallen = time * snowFallSpeed(heaviness: heaviness) * scale
                let sway = snowSway(heaviness: heaviness) * scale
                var flake = (dropDashPhase(seed: seed, ray: ray) * period + fallen).truncatingRemainder(dividingBy: period) - period
                while flake < rayLength {
                    let p = point(flake, sway * sin(flake / (snowSwayWavelength * scale) * 2 * .pi + CGFloat(ray) * 2.1))
                    path.addEllipse(in: CGRect(x: p.x - diameter / 2, y: p.y - diameter / 2, width: diameter, height: diameter))
                    flake += period
                }
                continue
            }

            let width = rainDropWidth(heaviness: heaviness, dialHeight: size.height)
            let dash = rainDash(heaviness: heaviness, dialHeight: size.height)
            let length = max(dash[0], width)
            let period = length + dash[1]

            // Drops fall towards the dial, the bigger ones faster
            let fallen = time * rainFallSpeed(heaviness: heaviness) * scale
            var tail = (fallen - rainDashPhase(seed: seed, ray: ray) * period).truncatingRemainder(dividingBy: period) - period
            while tail < rayLength {
                // Drops crossing the ends of the ray are cut off, like the dashes were
                let start = max(tail, 0)
                let end = min(tail + length, rayLength)
                if end - start > width / 2 {
                    // Pointed tail, round head
                    let r = min(width / 2, (end - start) / 2)
                    let k = 0.5523 * r
                    let head = end - r
                    path.move(to: point(start))
                    path.addLine(to: point(head, r))
                    path.addCurve(to: point(head + r), control1: point(head + k, r), control2: point(head + r, k))
                    path.addCurve(to: point(head, -r), control1: point(head + r, -k), control2: point(head + k, -r))
                    path.closeSubpath()
                }
                tail += period
            }
        }
        context.fill(path, with: .color(snow ? snow_color : rainColor))
    }
}

struct StarRays: View {
    let ray_density: Double
    var start_degree = 0.0
    var end_degree = 360.0

    // Opacity of the star at a given degree
    var starOpacity: (Double) -> Double = { _ in 1 }

    var body: some View {
        Canvas { context, size in
            let a = 2.5
            let b = 3.5

            let degrees = end_degree - start_degree
            let number_of_rays = Int(Double(degrees) * ray_density)

            if number_of_rays < 0 {
                return
            }

            for i in 0..<number_of_rays {
                let degree = start_degree + CGFloat(i) / ray_density
                let opacity = starOpacity(degree)
                if opacity <= 0 { continue }
                let size_a : CGFloat = size.height/a
                let size_b : CGFloat = size.height/b

                let radians = .pi - degree.degreesToRadians
                let x = sin(radians) * size_a + size.width / 2
                let y = cos(radians) * size_a + size.height / 2
                let x2 = sin(radians) * size_b + size.width / 2
                let y2 = cos(radians) * size_b + size.height / 2

                let r = star_field_random_numbers[i]
                let s = star_field_random_numbers2[i]
                assert(r >= 0 && r <= 1.0)

                let sx = x2 + (x - x2) * r
                let sy = y2 + (y - y2) * r

                var p = CanvasPath()
                addStar(p: &p, s: 70.0 * s, x: sx, y: sy)
                context.fill(p, with: .color(Color.white.opacity(opacity)))
            }
        }
    }
}

// Lightning striking from the cloud down to the ground. Each bolt is a jagged channel with a branch or two forking off
// it, different for every strike. When animated, each bolt strikes every few seconds at random and flickers with the
// return strokes of a real flash, which run down the main channel without the branches.
struct LightningStrikes: View {
    let a: CGFloat
    let b: CGFloat
    var start_degree = 0.0
    var end_degree = 360.0
    var seed = 0

    @Environment(\.animatePrecipitation) var animate
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let paused = !animate || reduceMotion
        // Faster than the rain, so the short flashes aren't missed between frames
        TimelineView(.animation(minimumInterval: 1 / 60, paused: paused)) { timeline in
            let time = paused ? nil : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            Canvas { context, size in
                draw(context: context, size: size, time: time)
            }
        }
    }

    // Draws every bolt when `time` is nil, otherwise only the ones flashing at that time
    func draw(context: GraphicsContext, size: CGSize, time: Double?) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let scale = size.height / 350
        let outer = size.height / a
        let length = outer - size.height / b
        let slotWidth = (end_degree - start_degree) / Double(lightning_bolts_per_hour)
        for slot in 0..<lightning_bolts_per_hour {
            var strike = 0
            var brightness = 1.0
            var branched = true
            if let time {
                let cycle = 2.5 + 3 * lightningRandom(seed, slot)
                strike = Int(floor(time / cycle))
                // Some cycles have no strike, so the bolts don't come at a steady beat
                guard lightningRandom(seed, slot, strike, 1) < 0.6 else { continue }
                let sinceStrike = time - Double(strike) * cycle - lightningRandom(seed, slot, strike, 2) * (cycle - 0.5)
                let returnStrokes = 1 + Int(lightningRandom(seed, slot, strike, 3) * 3)
                guard let pulse = lightningPulse(sinceStrike, returnStrokes: returnStrokes) else { continue }
                brightness = pulse.brightness
                branched = pulse.first
            }

            let degree = start_degree + (Double(slot) + 0.25 + 0.5 * lightningRandom(seed, slot, strike, 4)) * slotWidth
            let radians = CGFloat.pi - degree.degreesToRadians
            let u = CGPoint(x: -sin(radians), y: -cos(radians))
            let v = CGPoint(x: -u.y, y: u.x)
            func point(_ p: CGPoint) -> CGPoint {
                CGPoint(
                    x: center.x + u.x * (p.x - outer) + v.x * p.y,
                    y: center.y + u.y * (p.x - outer) + v.y * p.y
                )
            }
            func path(_ points: [CGPoint]) -> CanvasPath {
                CanvasPath { $0.addLines(points.map(point)) }
            }

            let channel = lightningChannel(length: length, key: Int(lightningRandom(seed, slot, strike, 5) * 1e9))
            let main = path(channel.main)
            var branches = CanvasPath()
            if branched {
                for branch in channel.branches {
                    branches.addPath(path(branch))
                }
            }

            var context = context
            context.opacity = brightness
            func stroke(_ path: CanvasPath, _ color: Color, _ width: CGFloat) {
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round))
            }
            // black outline, so the bolts stand out from the rain, then the white-hot core of the main channel
            stroke(main, .black, 3.4)
            stroke(branches, .black, 2.6)
            stroke(main, lightning_color, 1.4)
            stroke(branches, lightning_color, 0.6)
            stroke(main, .white, 0.6)
        }
    }
}

private let lightning_bolts_per_hour = 3

// Brightness of a flash `t` seconds after it starts: a bright first stroke, then up to two fainter return strokes down
// the same channel, with dark gaps in between. Nil while the channel is dark.
func lightningPulse(_ t: Double, returnStrokes: Int) -> (brightness: Double, first: Bool)? {
    let strokes: [(start: Double, length: Double, peak: Double)] = [(0, 0.08, 1), (0.14, 0.06, 0.85), (0.27, 0.05, 0.7)]
    for (i, s) in strokes.prefix(returnStrokes).enumerated() where t >= s.start && t < s.start + s.length {
        return (s.peak * (1 - 0.4 * (t - s.start) / s.length), i == 0)
    }
    return nil
}

// The jagged channel of one bolt and the branches forking off it, as points of (distance down from the cloud,
// distance across)
func lightningChannel(length: CGFloat, key: Int) -> (main: [CGPoint], branches: [[CGPoint]]) {
    var draws = 0
    func random() -> CGFloat {
        draws += 1
        return lightningRandom(key, draws)
    }
    let steps = 5
    let step = length / CGFloat(steps)
    var coarse = [CGPoint.zero]
    var across: CGFloat = 0
    for n in 1...steps {
        // Sharp kinks to either side, pulled back towards the middle so the bolt keeps heading down
        across += (random() * 2 - 1) * step * 0.8 - across * 0.35
        let down = n == steps ? length : (CGFloat(n) + (random() - 0.5) * 0.5) * step
        coarse.append(CGPoint(x: down, y: across))
    }
    // Smaller kinks within each of the big ones, the way a real channel is jagged at every scale
    var main = [coarse[0]]
    for (from, to) in zip(coarse, coarse.dropFirst()) {
        let jitter = (random() * 2 - 1) * 0.3
        main.append(CGPoint(x: (from.x + to.x) / 2 - (to.y - from.y) * jitter, y: (from.y + to.y) / 2 + (to.x - from.x) * jitter))
        main.append(to)
    }
    var branches: [[CGPoint]] = []
    for _ in 0..<(1 + Int(random() * 2)) {
        // Forks off the upper part of the channel and peters out partway down, off to one side
        var p = main[1 + Int(random() * 4)]
        let side: CGFloat = random() < 0.5 ? -1 : 1
        var branch = [p]
        for _ in 0..<(2 + Int(random() * 2)) where p.x < length * 0.7 {
            p.x += step * (0.6 + 0.5 * random())
            p.y += side * step * (0.3 + 0.8 * random())
            branch.append(p)
        }
        branches.append(branch)
    }
    return (main, branches)
}

// A random number in 0..<1 that is always the same for the same values
func lightningRandom(_ values: Int...) -> Double {
    var x: UInt64 = 0
    for value in values {
        x = x &+ UInt64(bitPattern: Int64(value)) &+ 0x9E3779B97F4A7C15
        x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
        x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
        x ^= x >> 31
    }
    return Double(x >> 11) / Double(UInt64(1) << 53)
}

func createDate(year: Int, month: Int, day: Int, hour: Int) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day
    return components.date!
}

func datetimeToday(hour: Int) -> Date{
    let now = Date()
    var components = Calendar.current.dateComponents([.era, .year, .month, .day, .timeZone, .calendar], from: now)
    components.hour = hour
    components.minute = 0
    components.second = 0
    components.nanosecond = 0
    return components.date!
}

// Width of the rain drops on a dial of the given height: heavier rain has bigger drops
func rainDropWidth(heaviness: Double, dialHeight: CGFloat) -> CGFloat {
    max(0.6, (0.7 + 1.5 * heaviness) * dialHeight / 350)
}

// Length of the rain drops and the gap between them along a ray, on a dial of the given height: drizzle is short drops
// with gaps between them, heavy rain long streaks
func rainDash(heaviness: Double, dialHeight: CGFloat) -> [CGFloat] {
    let scale = dialHeight / 350
    return [(1 + 6 * heaviness) * scale, (3 - 0.5 * heaviness) * scale]
}

// Diameter of the snowflakes, and the gap between them along a ray, on a dial of the given height: heavier snowfall has
// bigger and more tightly packed flakes
func snowFlakeDiameter(heaviness: Double, dialHeight: CGFloat) -> CGFloat {
    max(0.8, (1.1 + 1.4 * heaviness) * dialHeight / 350)
}

func snowFlakeGap(heaviness: Double, dialHeight: CGFloat) -> CGFloat {
    (3.5 - 1.5 * heaviness) * dialHeight / 350
}

// How fast rain drops and snowflakes fall, in points per second on a dial 350 points tall. Real drops fall at 2-9 m/s
// and flakes at around 1 m/s, so the snow drifts down many times slower than the rain.
func rainFallSpeed(heaviness: Double) -> Double {
    12.5 + 12.5 * heaviness
}

func snowFallSpeed(heaviness: Double) -> Double {
    2 + 1 * heaviness
}

// How far the snowflakes sway to the sides as they fall, and how far they fall for each sway back and forth, on a dial
// 350 points tall
func snowSway(heaviness: Double) -> Double {
    0.8 + 0.4 * heaviness
}

let snowSwayWavelength: CGFloat = 10

// Fraction of the full rain_density drawn: the drops are only a little sparser in light precipitation, so the rain
// still reads as rain
func dropDensityScale(heaviness: Double) -> Double {
    0.8 + 0.2 * heaviness
}

// Offsets each snow ray's flakes by a fixed random fraction of flake plus gap, so the flakes are scattered instead of
// lining up in rings
func dropDashPhase(seed: Int, ray: Int) -> CGFloat {
    star_field_random_numbers[(seed * 31 + ray) % star_field_random_numbers.count]
}

// Offsets each rain ray's drops, as a fraction of drop plus gap, by roughly half of that from the ray beside it, so
// neighboring streaks always alternate cleanly. The step is jittered so that every other ray doesn't line up in rings.
func rainDashPhase(seed: Int, ray: Int) -> CGFloat {
    var phase = dropDashPhase(seed: seed, ray: 0)
    for i in 0..<ray {
        phase += 0.35 + 0.3 * dropDashPhase(seed: seed, ray: i + 1)
    }
    return phase.truncatingRemainder(dividingBy: 1)
}

let weekday_number_to_string = [
    1: "Sunday",
    2: "Monday",
    3: "Tuesday",
    4: "Wednesday",
    5: "Thursday",
    6: "Friday",
    7: "Saturday",
]


func datetime_to_degrees(sunrise: Date, sunset: Date, start: Int, timeZone: TimeZone = .current) -> (Double, Double) {
    let myStart = Double(start).truncatingRemainder(dividingBy: 24) - 0.5
    let from = 1/12 * max(0, Double(sunrise.fractionalHour(in: timeZone) - myStart))
    let to = 1/12 * min(11.9, Double(sunset.fractionalHour(in: timeZone) - myStart))
    let x = 360/12.0/2
    return (360 * from - x, 360 * to - x)
}

func uvToLineWidth(_ uvIndex: Float) -> CGFloat {
    // UV index typically ranges 0-11+
    // Scale line width from 0.5 (low UV) to 3 (extreme UV)
    let clamped = min(max(uvIndex, 0), 11)
    return CGFloat(0.5 + clamped * 0.25)
}

func uvToColor(_ uvIndex: Float) -> Color {
    // UV index color scale:
    // 0-5: Yellow (low/moderate)
    // 6-7: Orange (high)
    // 8+: Purple (very high/extreme)
    if uvIndex < 6 {
        return Color.yellow
    } else if uvIndex < 8 {
        return Color.orange
    } else {
        return Color.purple
    }
}

// A color's sRGB components, for blending. Getting them goes through UIKit and CoreGraphics, which is slow enough that
// code blending colors for every ray should get them once up front.
struct RGBA {
    var red, green, blue, alpha: CGFloat

    init(_ color: Color) {
        #if os(Android)
        (red, green, blue, alpha) = colorComponents(color)
        #else
        red = 0; green = 0; blue = 0; alpha = 0
        if let srgb = UIColor(color).cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil) {
            let components = srgb.components ?? [0, 0, 0, 1]
            red = components.count > 0 ? components[0] : 0
            green = components.count > 1 ? components[1] : 0
            blue = components.count > 2 ? components[2] : 0
            alpha = components.count > 3 ? components[3] : 1
        }
        #endif
    }

    func blended(with other: RGBA, ratio: Double) -> Color {
        let r = CGFloat(min(1, max(0, ratio)))
        return Color(
            red: Double(red + (other.red - red) * r),
            green: Double(green + (other.green - green) * r),
            blue: Double(blue + (other.blue - blue) * r),
            opacity: Double(alpha + (other.alpha - alpha) * r)
        )
    }
}

func blendColors(_ c1: Color, _ c2: Color, ratio: Double) -> Color {
    RGBA(c1).blended(with: RGBA(c2), ratio: ratio)
}

// Sunlight fades in from when the sun is this many degrees below the horizon, and is at full strength once it's this high
private let twilight_elevation = -4.0
private let full_sun_elevation = 8.0

// Stars are all out once the sun is this far below the horizon, and gone once it's this high
private let all_stars_elevation = -8.0
private let stars_gone_elevation = 0.0

// The start of each local clock hour around a dial starting at hour `start`, plus the hours on either side. Calendar
// math takes several microseconds per call, far too slow to do for every ray and star, so it's done once per dial here.
struct DialHours {
    let startOfToday: Date
    let start: Int
    let timeZone: TimeZone
    private let dates: [Date]

    init(startOfToday: Date, start: Int, timeZone: TimeZone) {
        self.startOfToday = startOfToday
        self.start = start
        self.timeZone = timeZone
        let hours = Array(-1...13)
        let first = startOfToday.addingLocalHours(start + hours.first!, in: timeZone)
        let last = startOfToday.addingLocalHours(start + hours.last!, in: timeZone)
        if last.timeIntervalSince(first) == Double(hours.count - 1) * 3600 {
            // No daylight saving change in between, so the hours are simply an hour apart
            dates = hours.indices.map { first.addingTimeInterval(Double($0) * 3600) }
        } else {
            dates = hours.map { startOfToday.addingLocalHours(start + $0, in: timeZone) }
        }
    }

    // The start of local clock hour `hour`, counted from midnight today
    func date(hour: Int) -> Date {
        let index = hour - start + 1
        guard dates.indices.contains(index) else { return startOfToday.addingLocalHours(hour, in: timeZone) }
        return dates[index]
    }

    // The moment a point on the dial stands for
    func date(degree: Double) -> Date {
        let hours = Double(start) + degree / 30
        let hour = floor(hours)
        return date(hour: Int(hour)).addingTimeInterval((hours - hour) * 3600)
    }
}

// 0 (no sun) to 1 (full sun), eased so the fade has no hard start or end
func sunlightStrength(elevation: Double) -> Double {
    let x = min(1, max(0, (elevation - twilight_elevation) / (full_sun_elevation - twilight_elevation)))
    return x * x * (3 - 2 * x)
}

// Start and end degree of an hour on the dial, leaving a gap at the top
func hourDegrees(_ hour: Int) -> (Double, Double) {
    let k = (hour % 12 + 12) % 12
    let mid = Double(k * 30)
    return (mid - 15.0, mid + 15.0 - (k == 11 ? 2.1 : 0))
}

struct Daylight : View {
    var start : Int
    var sunrise: Date?
    var sunset: Date?
    var weather: [Date: Weather] = [:]
    var showUVRays: Bool = false
    var startOfToday: Date = Date()
    var timeZone: TimeZone = .current
    var sunRayDensityScale: Double = 1.0
    var coordinate: CLLocationCoordinate2D? = nil

    var dialHours: DialHours { DialHours(startOfToday: startOfToday, start: start, timeZone: timeZone) }

    // Sunrise to sunset in dial degrees
    var litDegrees: (Double, Double)? {
        guard let sunrise, let sunset else { return nil }
        return datetime_to_degrees(sunrise: sunrise, sunset: sunset, start: start, timeZone: timeZone)
    }

    // How strong the sun is at a point on the dial, following its elevation so dawn and dusk fade gradually.
    // Without a location it's just on from sunrise to sunset.
    func sunlight(at degree: Double, hours: DialHours) -> Double {
        if let coordinate {
            return sunlightStrength(elevation: sunElevation(date: hours.date(degree: degree), coordinate: coordinate))
        }
        guard let lit = litDegrees else { return 0 }
        return degree >= lit.0 && degree < lit.1 ? 1 : 0
    }

    func isLit(hour: Int) -> Bool {
        if coordinate != nil {
            return true
        }
        guard let lit = litDegrees else { return false }
        let (hourFrom, hourTo) = hourDegrees(hour)
        return hourTo > lit.0 && hourFrom < lit.1
    }

    var body : some View {
        if coordinate == nil && litDegrees == nil {
            Text("")
        }
        else if showUVRays {
            let hours = dialHours
            // Draw individual rays per hour with UV-based thickness and color fading
            ForEach(0..<12, id: \.self) { id in
                let hour = id + start
                let startDatetime = hours.date(hour: hour)
                let (hourFrom, hourTo) = hourDegrees(hour)

                if let hourWeather = weather[startDatetime], isLit(hour: hour) {
                    let centerLineWidth = uvToLineWidth(hourWeather.uvIndex)
                    let centerColor = uvToColor(hourWeather.uvIndex)

                    // Data from adjacent hours, if they get any sun
                    let prevWeather = isLit(hour: hour - 1) ? weather[hours.date(hour: hour - 1)] : nil
                    let nextWeather = isLit(hour: hour + 1) ? weather[hours.date(hour: hour + 1)] : nil

                    let prevColor = prevWeather.map { uvToColor($0.uvIndex) } ?? centerColor
                    let nextColor = nextWeather.map { uvToColor($0.uvIndex) } ?? centerColor
                    let prevLineWidth = prevWeather.map { uvToLineWidth($0.uvIndex) } ?? centerLineWidth
                    let nextLineWidth = nextWeather.map { uvToLineWidth($0.uvIndex) } ?? centerLineWidth

                    // Edge values are the midpoint between this hour and adjacent hours
                    ColoredRays(
                        a: 2.6,
                        b: circle_inner_diameter,
                        ray_density: sun_ray_density * sunRayDensityScale,
                        wiggle_a: true,
                        start_degree: hourFrom,
                        end_degree: hourTo,
                        colorBefore: blendColors(prevColor, centerColor, ratio: 0.5),
                        colorCenter: centerColor,
                        colorAfter: blendColors(centerColor, nextColor, ratio: 0.5),
                        lineWidthBefore: (prevLineWidth + centerLineWidth) / 2,
                        lineWidthCenter: centerLineWidth,
                        lineWidthAfter: (centerLineWidth + nextLineWidth) / 2,
                        rayOpacity: { sunlight(at: $0, hours: hours) }
                    )
                }
            }
        }
        else {
            let (from, to) = coordinate == nil ? litDegrees! : (-15.0, 342.0)
            let hours = dialHours
            ColoredRays(a: 2.6, b: circle_inner_diameter, ray_density: sun_ray_density * sunRayDensityScale, wiggle_a: true, start_degree: from, end_degree: to, rayOpacity: { sunlight(at: $0, hours: hours) })
        }
    }
}

struct Night : View {
    var start : Int
    var sunrise: Date?
    var sunset: Date?
    var timeZone: TimeZone = .current
    var startOfToday: Date = Date()
    var coordinate: CLLocationCoordinate2D? = nil
    var weather: [Date: Weather] = [:]

    // The spans of the dial hidden by fog, the same spans as the fog drawn by Clock
    func fogSpans(hours: DialHours) -> [(Double, Double)] {
        (0..<12).compactMap { id in
            guard weather[hours.date(hour: id + start)]?.weatherType == .fog else { return nil }
            let (from, to) = hourDegrees(id + start)
            return (from - 1, to + 1)
        }
    }

    // Stars fade out as the sky brightens, mirroring the sun rays fading in, and fog hides them
    func starOpacity(at degree: Double, hours: DialHours, fog: [(Double, Double)]) -> Double {
        if fog.contains(where: { degree >= $0.0 && degree <= $0.1 }) { return 0 }
        guard let coordinate else { return 1 }
        let elevation = sunElevation(date: hours.date(degree: degree), coordinate: coordinate)
        let x = min(1, max(0, (elevation - stars_gone_elevation) / (all_stars_elevation - stars_gone_elevation)))
        return x * x * (3 - 2 * x)
    }

    var body : some View {
        let hours = DialHours(startOfToday: startOfToday, start: start, timeZone: timeZone)
        let fog = fogSpans(hours: hours)
        let opacity = { (degree: Double) in starOpacity(at: degree, hours: hours, fog: fog) }
        if coordinate != nil {
            StarRays(ray_density: star_density, start_degree: -15, end_degree: 360 - 15, starOpacity: opacity)
        }
        else if let sunrise = sunrise, let sunset = sunset {
            let (from, to) = datetime_to_degrees(sunrise: sunrise, sunset: sunset, start: start, timeZone: timeZone)
            if start % 24 == 0 {
                StarRays(ray_density: star_density, start_degree: -15, end_degree: from, starOpacity: opacity)
            }
            else {
                StarRays(ray_density: star_density, start_degree: to, end_degree: 360 - 15, starOpacity: opacity)
            }
        }
        else {
            Text("")
        }
    }
}

// Temperature color is blended linearly between these stops, and clamped outside them
let temperature_color_stops: [(Float, Color)] = [
    (-5, Color(cold)),
    (3, Color(coldish)),
    (20, Color(nice)),
    (24, Color(nice)),
    (27, Color(warm)),
    (29, Color(warmer)),
    (32, Color(hot)),
]

private let temperature_color_stops_rgba = temperature_color_stops.map { ($0.0, RGBA($0.1)) }

func color_from_temperature(_ temp: Float) -> Color {
    guard temp > temperature_color_stops[0].0 else {
        return temperature_color_stops[0].1
    }
    for (lower, upper) in zip(temperature_color_stops_rgba, temperature_color_stops_rgba.dropFirst()) where temp <= upper.0 {
        return lower.1.blended(with: upper.1, ratio: Double((temp - lower.0) / (upper.0 - lower.0)))
    }
    return temperature_color_stops.last!.1
}

// Draws text in the system font centered on a point, with its frame snapped to the pixel grid the way a Text view's is,
// so it renders as crisply as one
func drawSnapped(_ string: String, fontSize: CGFloat, color: Color, centeredAt center: CGPoint, in context: GraphicsContext) {
    #if os(Android)
    context.drawText(string, fontSize: fontSize, color: color, centeredAt: center)
    #else
    // verbatim, since a localized Text looks itself up in the string tables, which is most of its cost
    let text = Text(verbatim: string)
        .font(Font.system(size: fontSize))
        .foregroundColor(color)
    let resolved = context.resolve(text)
    let scale = context.environment.displayScale
    let size = resolved.measure(in: CGSize(width: CGFloat.infinity, height: .infinity))
    let origin = CGPoint(
        x: ((center.x - size.width / 2) * scale).rounded() / scale,
        y: ((center.y - size.height / 2) * scale).rounded() / scale
    )
    context.draw(resolved, at: origin, anchor: .topLeading)
    #endif
}

// The temperature of each hour around the outside of the dial. All the labels are drawn in one Canvas, which is about
// twice as fast as a Text view per hour.
struct Temperatures : View {
    // Weather of each hour, from the top of the dial, nil where there is none
    let weather : [Weather?]
    let unit: String
    var useApparentTemperature: Bool = false

    func temperature(weather: Weather) -> Int {
        let value = useApparentTemperature ? weather.apparentTemperature : weather.temperature
        if unit == "F" {
            return Int(value * 9 / 5 + 32)
        }
        else {
            return Int(round(value))
        }
    }

    var body : some View {
        Canvas { context, frame in
            #if os(watchOS)
            let iconSize = frame.height / 4.5
            #else
            let iconSize = frame.height / 5.0
            #endif
            let fontSize = iconSize / 3.2

            for (id, weather) in weather.enumerated() {
                guard let weather else { continue }
                let radians : CGFloat = CGFloat.pi - 2.0 * CGFloat.pi / 12.0 * CGFloat(id)
                let size : CGFloat = frame.height * 0.45
                let x: CGFloat = sin(radians) * size + frame.width / 2 - 2 + 3
                let y: CGFloat = cos(radians) * size + frame.height / 2 - 2 + 4
                drawSnapped(
                    "\(self.temperature(weather: weather))°",
                    fontSize: fontSize,
                    color: color_from_temperature(weather.apparentTemperature),
                    centeredAt: CGPoint(x: x, y: y),
                    in: context
                )
            }
        }
    }
}

// The hour numbers inside the dial, drawn in one Canvas like Temperatures
struct HourLabels : View {
    let start : Int

    var body : some View {
        Canvas { context, frame in
            for id in 0..<12 {
                let hour = (id + start) % 24
                let radians : CGFloat = CGFloat.pi - 2.0 * CGFloat.pi / 12.0 * CGFloat(id)
                let size : CGFloat = frame.height * 0.225
                let x = sin(radians) * size + frame.width / 2
                let y = cos(radians) * size + frame.height / 2
                drawSnapped("\(hour)", fontSize: frame.height / 25.0, color: dial_gray, centeredAt: CGPoint(x: x, y: y), in: context)
            }
        }
    }
}

let hour_slice = 360/12

func hourToStartDegree(hour: Int) -> Int {
    assert(hour >= 0)
    assert(hour <= 24)
    if hour > 12 {
        return hourToStartDegree(hour: hour - 12)
    }
    let x = hour * hour_slice
    return x - hour_slice / 2
}

func hourToEndDegree(hour: Int) -> Int {
    return hourToStartDegree(hour: hour) + hour_slice
}

// A thin light rim along the outer edge of each cloud circle, varying in brightness from circle to circle so an evenly
// overcast day isn't flat. The rim is left out where neighboring circles overlap, so it follows the scalloped outline.
private let cloud_rim_width = 0.7
private let cloud_rim_min_opacity = 0.1
private let cloud_rim_max_opacity = 0.45
// How far around the circle the rim reaches, in degrees either side of straight out from the dial
private let cloud_rim_extent = 70.0

struct CloudRims: View {
    let from: Double
    let to: Double
    let cloudSize: CGFloat
    // Picks this band's fixed variation in rim brightness
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let start_degree = from + cloud_offset
            let count = Int((to + cloud_offset - start_degree) * cloud_ray_density)
            if count <= 0 { return }

            // Each circle is a round-capped line from `inner` to `outer`, like the rays drawn by CloudBand
            let circles: [(inner: CGPoint, outer: CGPoint, outward: CGFloat)] = (0..<count).map { i in
                let degree = start_degree + Double(i) / cloud_ray_density
                let radians: CGFloat = .pi - degree.degreesToRadians
                let radiusA = size.height / cloud_diameter
                let radiusB = size.height / cloud_diameter2 * (wiggle_c_set.contains(i) ? cloud_wiggle_size : 1)
                func point(_ radius: CGFloat) -> CGPoint {
                    CGPoint(x: size.width / 2 + sin(radians) * radius, y: size.height / 2 + cos(radians) * radius)
                }
                return (point(min(radiusA, radiusB)), point(max(radiusA, radiusB)), atan2(cos(radians), sin(radians)))
            }
            let radius = cloudSize / 2

            func distance(_ p: CGPoint, toLineFrom a: CGPoint, to b: CGPoint) -> CGFloat {
                let ab = CGPoint(x: b.x - a.x, y: b.y - a.y)
                let lengthSquared = ab.x * ab.x + ab.y * ab.y
                let t = lengthSquared == 0 ? 0 : max(0, min(1, ((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / lengthSquared))
                return hypot(p.x - (a.x + ab.x * t), p.y - (a.y + ab.y * t))
            }

            for (i, circle) in circles.enumerated() {
                let r = star_field_random_numbers[(seed * 13 + i) % star_field_random_numbers.count]
                let color = Color.white.opacity(cloud_rim_min_opacity + (cloud_rim_max_opacity - cloud_rim_min_opacity) * r)
                let rimRadius = radius - cloud_rim_width / 2
                func rimPoint(_ angle: CGFloat) -> CGPoint {
                    CGPoint(x: circle.outer.x + cos(angle) * rimRadius, y: circle.outer.y + sin(angle) * rimRadius)
                }
                func isVisible(_ p: CGPoint) -> Bool {
                    !circles.indices.contains { j in j != i && distance(p, toLineFrom: circles[j].inner, to: circles[j].outer) < radius }
                }

                // The visible pieces of the rim, stroked together
                var rim = CanvasPath()
                let step: CGFloat = 4.0.degreesToRadians
                var angle = circle.outward - cloud_rim_extent.degreesToRadians
                while angle < circle.outward + cloud_rim_extent.degreesToRadians {
                    let next = angle + step
                    if isVisible(rimPoint(angle)) && isVisible(rimPoint(next)) {
                        // Without the move, addArc would join the visible pieces with straight lines
                        rim.move(to: rimPoint(angle))
                        rim.addArc(center: circle.outer, radius: rimRadius, startAngle: .radians(angle), endAngle: .radians(next), clockwise: false)
                    }
                    angle = next
                }
                context.stroke(rim, with: .color(color), lineWidth: cloud_rim_width)
            }
        }
    }
}

// The shadow clouds cast on the sun rays and stars beneath them: a ring under the cloud band, as dark as the clouds are
// heavy, and blended into the neighboring hours so the light doesn't jump at the hour boundaries. Each run of cloudy
// hours is filled once, with a gradient around the dial.
struct CloudShadow: View {
    // Shade of each hour's clouds, from the top of the dial, nil where there are none
    let shades: [Double?]

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = size.height / cloud_diameter
            let inner = size.height / circle_inner_diameter
            // Gradient locations go around the dial from the middle of the gap at the top, so the seam where the gradient
            // wraps around is where nothing is drawn
            let seam = (hourDegrees(11).1 - 360 + hourDegrees(0).0) / 2
            func location(_ degree: Double) -> Double { (degree - seam) / 360 }
            func angle(_ degree: Double) -> Angle { .degrees(degree - 90) }

            var stops: [Gradient.Stop] = []
            var path = CanvasPath()
            var runStart: Double? = nil
            for id in shades.indices {
                guard let shade = shades[id] else { continue }
                let (from, to) = hourDegrees(id)
                // Halfway to the neighboring hour's shade, or to no shadow next to a clear hour. Across the break at
                // the top of the dial the shadow just continues as it is.
                func edge(_ neighbor: Int) -> Double {
                    guard shades.indices.contains(neighbor) else { return shade }
                    return (shade + (shades[neighbor] ?? 0)) / 2
                }
                stops += [
                    .init(color: .black.opacity(edge(id - 1)), location: location(from)),
                    .init(color: .black.opacity(shade), location: location((from + to) / 2)),
                    .init(color: .black.opacity(edge(id + 1)), location: location(to)),
                ]

                // The first sun ray is right at the start of the dial, so the shadow reaches a little before it to cover
                // the whole ray, not just half of it
                runStart = runStart ?? (id == 0 ? from - 1 : from)
                if shades.indices.contains(id + 1) && shades[id + 1] != nil { continue }
                path.addArc(center: center, radius: outer, startAngle: angle(runStart!), endAngle: angle(to), clockwise: false)
                path.addArc(center: center, radius: inner, startAngle: angle(to), endAngle: angle(runStart!), clockwise: true)
                path.closeSubpath()
                runStart = nil
            }
            if stops.isEmpty { return }
            context.fill(path, with: .conicGradient(Gradient(stops: stops), center: center, angle: angle(seam)))
        }
    }
}

// Smaller circles in the gaps between the cloud circles, on the side towards the dial center, so the cloud bottoms are
// flatter than the tops, like real cumulus, while still a little bumpy. Each filler sits halfway between two circles.
// Size of a filler circle, relative to the cloud circles
private let cloud_filler_scale = 0.6
// How far above the bottom of the cloud circles the fillers reach down to, relative to the cloud circle radius
private let cloud_filler_lift = 0.1

struct CloudFillers: Shape {
    let start_degree: Double
    let end_degree: Double
    let cloudSize: CGFloat
    // Include the filler after the last circle, between it and the next hour's first circle
    var trailing = true
    var onlyTrailing = false

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let count = Int((end_degree - start_degree) * cloud_ray_density)
        if count <= 0 { return p }
        let radius = cloudSize / 2
        let fillerRadius = radius * cloud_filler_scale
        let distance = rect.height / cloud_diameter - radius + radius * cloud_filler_lift + fillerRadius
        let range = onlyTrailing ? (count - 1)..<count : 0..<(trailing ? count : count - 1)
        for i in range {
            let degree = start_degree + (Double(i) + 0.5) / cloud_ray_density
            let radians = .pi - degree.degreesToRadians
            let center = CGPoint(x: sin(radians) * distance + rect.width / 2, y: cos(radians) * distance + rect.height / 2)
            p.addEllipse(in: CGRect(x: center.x - fillerRadius, y: center.y - fillerRadius, width: fillerRadius * 2, height: fillerRadius * 2))
        }
        return p
    }
}

// The circles at each end of a band are pulled a third of the way towards the neighboring hour's shade, so adjacent
// hours blend in even steps. A nil neighbor (no clouds, or across the break at the top of the dial) means no blending.
struct CloudBand: View {
    let from: Double
    let to: Double
    let shade: Double
    let previousShade: Double?
    let nextShade: Double?
    let cloudSize: CGFloat

    func color(towards neighborShade: Double?) -> Color {
        cloudBandColor(shade: shade + ((neighborShade ?? shade) - shade) / 3)
    }

    func band(_ selection: RaySelection, _ color: Color) -> some View {
        Rays(a: cloud_diameter, b: cloud_diameter2, ray_density: cloud_ray_density, wiggle_c: true, start_degree: from + cloud_offset, end_degree: to + cloud_offset, wiggle_size: cloud_wiggle_size, selection: selection)
            .stroke(color, style: StrokeStyle(lineWidth: cloudSize, lineCap: .round))
    }

    var body: some View {
        // Beneath the circles, so they only show in the gaps. The filler towards the next hour is drawn here rather
        // than by the next hour, so the next hour's circles and black border are drawn over it.
        CloudFillers(start_degree: from + cloud_offset, end_degree: to + cloud_offset, cloudSize: cloudSize, trailing: false)
            .fill(color(towards: nil))
        if let nextShade {
            CloudFillers(start_degree: from + cloud_offset, end_degree: to + cloud_offset, cloudSize: cloudSize, onlyTrailing: true)
                .fill(cloudBandColor(shade: (shade + nextShade) / 2))
        }
        band(.first, color(towards: previousShade))
        band(.inner, color(towards: nil))
        band(.last, color(towards: nextShade))
    }
}

struct Clock : View {
    var now: Date;
    var startOfToday: Date;
    var showDials: Bool
    var start : Int
    var weather : [Date: Weather]
    var sunrise : [NaiveDate: Date]
    var sunset : [NaiveDate: Date]
    let unit : String
    var showUVRays : Bool = false
    var timeZone: TimeZone = .current
    var useApparentTemperature: Bool = false
    var sunRayDensityScale: Double = 1.0
    var rainDensityScale: Double = 1.0
    var coordinate: CLLocationCoordinate2D? = nil


    // Shade of the hour `offset` hours away, if it's on this dial and has clouds
    func neighborShade(id: Int, offset: Int, hours: DialHours) -> Double? {
        let neighborId = id + offset
        guard neighborId >= 0 && neighborId < 12 else { return nil }
        return cloudShade(weather[hours.date(hour: id + start + offset)])
    }

    // Rain (or snow) heaviness `offset` hours away: dry hours, and hours with the other kind of precipitation, have
    // none, and across the break at the top of the dial the precipitation just continues as it is
    func neighborHeaviness(id: Int, offset: Int, heaviness: Double, snow: Bool, hours: DialHours) -> Double {
        let neighborId = id + offset
        guard neighborId >= 0 && neighborId < 12 else { return heaviness }
        guard let neighbor = weather[hours.date(hour: id + start + offset)],
              (neighbor.weatherType == .snow) == snow,
              neighbor.rainMillimeter > 0 || neighbor.weatherType == .rain else { return 0 }
        return neighbor.rainHeaviness
    }

    func cloudShade(_ weather: Weather?) -> Double? {
        guard let weather else { return nil }
        let rain = weather.rainMillimeter > 0 || weather.weatherType == .rain
        return cloudBandShade(weatherType: weather.weatherType, cloudCover: weather.cloudCover, rain: rain)
    }

    var body : some View {
        GeometryReader { (geometry) in
            let frame = geometry.size
            let hours = DialHours(startOfToday: startOfToday, start: start, timeZone: timeZone)
            let startTime = hours.date(hour: start)
            // Hours and minutes at the location, which can be in a different time zone than the phone
            let hour = now.fractionalHour(in: timeZone)
            let minutes = floor((hour - floor(hour)) * 60)
            let hourHandWidth = frame.height / 55
            let minuteHandWidth = frame.height / 95
            let weekday = Calendar.gregorian(in: timeZone).component(.weekday, from: startTime)
            let weekdayStr: String = start == 0 ? "Today" : start % 24 == 0 ? weekday_number_to_string[weekday]! : ""
            
            let cloud_size: CGFloat = geometry.size.height / 23

            
            ZStack {
                Night(start: start, sunrise: sunrise[startTime.getNaiveDate(in: timeZone)], sunset: sunset[startTime.getNaiveDate(in: timeZone)], timeZone: timeZone, startOfToday: startOfToday, coordinate: coordinate, weather: weather)
                Daylight(start: start, sunrise: sunrise[startTime.getNaiveDate(in: timeZone)], sunset: sunset[startTime.getNaiveDate(in: timeZone)], weather: weather, showUVRays: showUVRays, startOfToday: startOfToday, timeZone: timeZone, sunRayDensityScale: sunRayDensityScale, coordinate: coordinate)
                #if !os(watchOS) && !WIDGET_EXTENSION
                VStack {
                    Text("\(weekdayStr)").frame(maxWidth: .infinity, alignment: .leading)
                    .font(Font.system(size: 10))
                    .padding([.leading, .trailing])
                    .padding(.top, 5)
                    Spacer()
                }
                #endif

                // fades in with cloudiness, so thin clouds still let the sun through
                CloudShadow(shades: (0..<12).map { cloudShade(weather[hours.date(hour: $0 + start)]) })

                ForEach(0..<12, id: \.self) { id in
                    let startDatetime = hours.date(hour: id + start)
                    if let weather = weather[startDatetime] {
                        let (from, to) = hourDegrees(id + start)

                        let isNightTime = true
                        // Bool = (
//                        middleOfHour < sunrise[startTime.getNaiveDate()] ?? true
//                        ||
//                        middleOfHour > sunset[startTime.getNaiveDate()] ?? true
//                        middleOfHour > sunset[startTime.getNaiveDate()] ?? true
//                    )
                        
                        if weather.weatherType == .clear && isNightTime {
                            
                        }
                        
                        // Rain
                        
                        let rain  = weather.rainMillimeter > 0 || weather.weatherType == .rain
                        
                        // nil = no cloud band; otherwise 0 (thin white) ... 1 (dark overcast)
                        let cloudShade = cloudBandShade(weatherType: weather.weatherType, cloudCover: weather.cloudCover, rain: rain)

                        if weather.weatherType == .fog {
                            let blur_radius = frame.height / 60
                            Rays(a: cloud_diameter, b: circle_inner_diameter, ray_density: fog_density - 0.5, wiggle_a: true, wiggle_b: true, start_degree: from-1, end_degree: to+1, wiggle_size: 1.02)
                                .stroke(Color.black.opacity(0.7), style: StrokeStyle(lineWidth: 3, lineCap: .butt, dash: [2, ])).blur(radius: blur_radius)
                            Rays(a: cloud_diameter, b: circle_inner_diameter + 1.5, ray_density: fog_density - 0.5, wiggle_a: true, wiggle_b: true, start_degree: from-1, end_degree: to+1)
                                .stroke(fog_color.opacity(0.5), style: StrokeStyle(lineWidth: 4, lineCap: .butt, dash: [2,])).blur(radius: blur_radius)
                            Rays(a: cloud_diameter, b: circle_inner_diameter, ray_density: fog_density, wiggle_a: true, wiggle_b: true, start_degree: from-1, end_degree: to)
                                .stroke(fog_color, style: StrokeStyle(lineWidth: 1, lineCap: .butt, dash: [1, 1])).blur(radius: blur_radius)
                        }

                        if rain {
                            // bigger drops the heavier it is, blended towards the neighboring hours so it doesn't jump at
                            // the hour boundaries
                            let snow = weather.weatherType == .snow
                            let heaviness = weather.rainHeaviness
                            // At the break at the top of the dial the rain stops where the cloud it falls from does
                            let lastCloudCircle = from + cloud_offset + Double(Int((to - from) * cloud_ray_density) - 1) / cloud_ray_density
                            let cloudEnd = lastCloudCircle + (cloud_size / 2 / (frame.height / cloud_diameter)).radiansToDegrees
                            Precipitation(
                                a: cloud_diameter,
                                b: circle_inner_diameter,
                                ray_density: rain_density * rainDensityScale,
                                start_degree: from,
                                end_degree: (id + start) % 12 == 11 ? min(to, cloudEnd) : to,
                                snow: snow,
                                heavinessBefore: (neighborHeaviness(id: id, offset: -1, heaviness: heaviness, snow: snow, hours: hours) + heaviness) / 2,
                                heavinessCenter: heaviness,
                                heavinessAfter: (heaviness + neighborHeaviness(id: id, offset: 1, heaviness: heaviness, snow: snow, hours: hours)) / 2,
                                seed: id + start
                            )
                        }
                        
                        if weather.weatherType == .lightning {
                            LightningStrikes(a: bolt_diameter, b: bolt_diameter2, start_degree: from, end_degree: to, seed: id + start)
                        }
                        
                        if let shade = cloudShade {
                            // black border
                            Rays(a: cloud_diameter - dark_cloud_border_offset, b: cloud_diameter2 - dark_cloud_border_offset, ray_density: cloud_ray_density, wiggle_c: true, start_degree: from + cloud_offset, end_degree: to + cloud_offset, wiggle_size: cloud_wiggle_size)
                                .stroke(Color.black, style: StrokeStyle(lineWidth: cloud_size, lineCap: .round))

                            // cloud band, shaded continuously from white to dark grey by cloud cover
                            CloudBand(
                                from: from,
                                to: to,
                                shade: shade,
                                previousShade: neighborShade(id: id, offset: -1, hours: hours),
                                nextShade: neighborShade(id: id, offset: 1, hours: hours),
                                cloudSize: cloud_size
                            )
                            CloudRims(from: from, to: to, cloudSize: cloud_size, seed: id + start)
                        }
                        
//                        if weather.weatherType == .wind {
//                            let time = datetimeToday(hour: id + start)
//                            let hour = Calendar.current.dateComponents([.hour], from: time).hour!
//                            let radians : CGFloat = CGFloat.pi - 2.0 * CGFloat.pi / 12.0 * CGFloat(id)
//                            let size : CGFloat = frame.height * 0.31
//                            let x = sin(radians) * size + frame.width / 2
//                            let y = cos(radians) * size + frame.height / 2
//                            Wind().stroke(Color.black, lineWidth: 44).fill(Color.gray).rotationEffect(Angle.degrees(Double(hour) * 30.0)).scaleEffect(0.07).position(x: x, y: y)
//                        }

                    }
                }
                Temperatures(weather: (0..<12).map { weather[hours.date(hour: $0 + start)] }, unit: unit, useApparentTemperature: useApparentTemperature)

                // ground, or circle showing the break in the timeline
                Circle()
                    .trim(from: 0.0, to: 0.99)
                    .rotation(Angle.degrees(-105))
                    .fill(Color.black)
                    .stroke(dial_gray, lineWidth: 1)
                    .padding(frame.height * 0.2)
                    .scaleEffect(0.9)
                
                HourLabels(start: start)
                // Hour and minute dials
                if showDials {
                    ClockDial(now: now, progress: hour / 12.0, extraSize: 0.25).stroke(Color.white, style: StrokeStyle(lineWidth: hourHandWidth, lineCap: .round))
                    ClockDial(now: now, progress: minutes / 60.0, extraSize: 0.38).stroke(Color.white, style: StrokeStyle(lineWidth: minuteHandWidth, lineCap: .round))
                    Circle()
                        .fill(Color.white)
                        .frame(width: hourHandWidth * 1.8, height: hourHandWidth * 1.8)
                        .position(x: frame.width / 2, y: frame.height / 2)
                    // second
    //                ClockDial(now: now, progress: seconds / 60.0, extraSize: 0.5).stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            #if os(watchOS)
                .scaleEffect(1.4)
            #endif
        }
    }
}


// Pulses a view's opacity along a true sine wave while `enabled`. `phase` is driven
// linearly 0→1 on a forever loop; mapping it through a raised cosine gives a seamless
// sinusoid (full opacity at phase 0 and 1, `minOpacity` at 0.5) with no plateau at the
// peaks. Being Animatable, only the opacity is recomposited per frame — the wrapped
// view is not rebuilt.
struct SinePulse: ViewModifier, Animatable {
    var phase: Double
    var enabled: Bool
    var minOpacity: Double

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        let opacity: Double
        if enabled {
            let t = (1 - cos(phase * 2 * .pi)) / 2   // 0 → 1 → 0 across the cycle
            opacity = 1.0 - (1.0 - minOpacity) * t
        } else {
            opacity = 1.0
        }
        return content.opacity(opacity)
    }
}

struct Foo : View {
    let weather : [Date: Weather]
    let height : CGFloat
    let hour : Int
    let now : Date
    let size : CGSize
    var sunrise : [NaiveDate: Date]
    var sunset : [NaiveDate: Date]
    let unit: String
    let coordinate: CLLocationCoordinate2D?
    @Binding var selectedDay: Int
    var showUVRays: Bool = false
    var timeZone: TimeZone = .current
    var useApparentTemperature: Bool = false
    var loadState: LoadState = .loaded
    var onRetry: () -> Void = {}
    @State var pulsePhase: Double = 0

    var body: some View {
        // Only signal loading/error visually when we have no data to show yet.
        // A background refresh of already-loaded data shouldn't disturb the view.
        let isInitialLoading = weather.isEmpty && loadState == .loading
        let isFailed = weather.isEmpty && loadState == .failed

        ZStack {
            clock
                .modifier(SinePulse(phase: pulsePhase, enabled: isInitialLoading, minOpacity: 0.35))

            if isFailed {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 40))
                        .foregroundColor(.white.opacity(0.7))
                    Text("Couldn't load weather")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                    Button(action: onRetry) {
                        Text("Retry")
                            .font(.system(size: 18))
                            .padding(.horizontal, 24)
                            .padding(.vertical, 10)
                            .foregroundColor(.white)
                            .background(Capsule().fill(Color.white.opacity(0.15)))
                    }
                }
            }
        }
        .onAppear {
            updatePulse(loading: isInitialLoading)
            clampSelectedDay()
        }
        .onChange(of: isInitialLoading) { _, loading in updatePulse(loading: loading) }
        .onChange(of: showsTwoDays) { _, _ in clampSelectedDay() }
    }

    // The two day layout has one page fewer, so the last day is shown on the page before
    private func clampSelectedDay() {
        #if !os(watchOS)
        let lastPage = showsTwoDays ? forecast_days - 2 : forecast_days - 1
        if selectedDay > lastPage {
            selectedDay = lastPage
        }
        #endif
    }

    private func updatePulse(loading: Bool) {
        if loading {
            // Advance the phase linearly and forever; SinePulse maps it through a raised
            // cosine, so the *opacity* traces a true sine with no plateau at either end.
            pulsePhase = 0
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                pulsePhase = 1
            }
        } else {
            // A finite animation here replaces (and thus stops) the repeating one.
            withAnimation(.linear(duration: 0.25)) {
                pulsePhase = 0
            }
        }
    }

    // Wide enough to show two days side by side, like an unfolded phone or a landscape iPad
    var showsTwoDays: Bool {
        #if os(watchOS)
        return false
        #else
        return size.width >= size.height * two_day_min_aspect_ratio
        #endif
    }

    // The two 12 hour clocks of a day, stacked, with the moon in the corner
    func dayView(_ day: Int, width: CGFloat, screenHeight: CGFloat, fractionalHour: Double, startOfToday: Date) -> some View {
        let clockHeight = min(height, width * 0.9)
        return ZStack {
            HStack {
                Spacer()
                let moon_size = min(screenHeight/2, width) / 6.0

                let date = now.addingTimeInterval(TimeInterval(day * 24 * 60 * 60))
                // On a day with a lunar eclipse, show it at its greatest so it can be seen ahead of time.
                let eclipse = MoonAppearance.greatestEclipse(
                    from: startOfToday.addingLocalHours(day * 24, in: timeZone),
                    to: startOfToday.addingLocalHours((day + 1) * 24, in: timeZone),
                    coordinate: coordinate
                )

                Moon(date: eclipse ?? date, coordinate: coordinate).frame(width: moon_size, height: moon_size).padding(.trailing, 10).padding([.top, .leading], 20)
            }

            VStack {
                ForEach([day * 2, day * 2 + 1], id: \.self) { i in
                    let start = 12*i
                    let start_d = Double(start)
                    Clock(
                        now: now,
                        startOfToday: startOfToday,
                        showDials: fractionalHour > (start_d - 0.5) && fractionalHour < (start_d + 12 - 0.5),
                        start: start,
                        weather: weather,
                        sunrise: sunrise,
                        sunset: sunset,
                        unit: unit,
                        showUVRays: showUVRays,
                        timeZone: timeZone,
                        useApparentTemperature: useApparentTemperature,
                        coordinate: coordinate
                    ).frame(height: clockHeight)
                }
            }
        }
        .frame(width: width)
    }

    var clock: some View {
        let fractionalHour: Double = now.fractionalHour(in: timeZone)
        let startOfToday = now.startOfDay(in: timeZone)
        return GeometryReader { (geometry) in
            TabView(selection: $selectedDay) {
#if os(watchOS)
                ForEach(0..<12, id: \.self) { id in
                    let start1 = 12*id
                    Clock(
                        now: now,
                        startOfToday: startOfToday,
                        showDials: fractionalHour > (start1 - 0.5) && fractionalHour < (start1 + 12 - 0.5),
                        start: start1,
                        weather: weather,
                        sunrise: sunrise,
                        sunset: sunset,
                        unit: unit,
                        showUVRays: showUVRays,
                        timeZone: timeZone,
                        useApparentTemperature: useApparentTemperature,
                        coordinate: coordinate
                    )
                    .tag(id)
                }
#else
                // On a wide screen, like an unfolded phone, each page shows two days side by side and
                // swiping moves one day, so the last page has the last two days
                ForEach(0..<(showsTwoDays ? forecast_days - 1 : forecast_days), id: \.self) { page in
                    Group {
                        if showsTwoDays {
                            HStack(spacing: 0) {
                                dayView(page, width: size.width / 2, screenHeight: geometry.size.height, fractionalHour: fractionalHour, startOfToday: startOfToday)
                                dayView(page + 1, width: size.width / 2, screenHeight: geometry.size.height, fractionalHour: fractionalHour, startOfToday: startOfToday)
                            }
                        } else {
                            dayView(page, width: geometry.size.width, screenHeight: geometry.size.height, fractionalHour: fractionalHour, startOfToday: startOfToday)
                        }
                    }
                    .tag(page)
                }
#endif
            }
            #if targetEnvironment(macCatalyst)
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
            #else
            .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
            #endif
            .frame(width: size.width, height: size.height)
        }
    }
}

@Observable
class UserSettings {
    var hasChosenUnit: Bool {
        didSet {
            UserDefaults.standard.set(hasChosenUnit, forKey: "hasChosenUnit")
        }
    }

    var unit: String {
        didSet {
            UserDefaults.standard.set(unit, forKey: "unit")
            mirrorSettingsToSharedStore()
        }
    }

    var savedLocations: [SavedLocation] {
        didSet {
            if let encoded = try? JSONEncoder().encode(savedLocations) {
                UserDefaults.standard.set(encoded, forKey: "savedLocations")
            }
            SharedStore.saveLocations(savedLocations)
            WidgetReloader.reload()
        }
    }

    var selectedLocationIndex: Int {
        didSet {
            UserDefaults.standard.set(selectedLocationIndex, forKey: "selectedLocationIndex")
        }
    }

    var showUVRays: Bool {
        didSet {
            UserDefaults.standard.set(showUVRays, forKey: "showUVRays")
            mirrorSettingsToSharedStore()
        }
    }

    var animatePrecipitation: Bool {
        didSet {
            UserDefaults.standard.set(animatePrecipitation, forKey: "animatePrecipitation")
        }
    }

    var useApparentTemperature: Bool {
        didSet {
            UserDefaults.standard.set(useApparentTemperature, forKey: "useApparentTemperature")
            mirrorSettingsToSharedStore()
        }
    }

    private func mirrorSettingsToSharedStore() {
        SharedStore.saveSettings(unit: unit, showUVRays: showUVRays, useApparentTemperature: useApparentTemperature)
        WidgetReloader.reload()
    }

    init() {
        self.hasChosenUnit = UserDefaults.standard.bool(forKey: "hasChosenUnit")
        self.unit = UserDefaults.standard.string(forKey: "unit") ?? "C"
        self.selectedLocationIndex = UserDefaults.standard.integer(forKey: "selectedLocationIndex")
        self.showUVRays = UserDefaults.standard.bool(forKey: "showUVRays")
        self.useApparentTemperature = UserDefaults.standard.bool(forKey: "useApparentTemperature")
        self.animatePrecipitation = UserDefaults.standard.bool(forKey: "animatePrecipitation")

        if let data = UserDefaults.standard.data(forKey: "savedLocations"),
           let decoded = try? JSONDecoder().decode([SavedLocation].self, from: data) {
            self.savedLocations = decoded
        } else {
            self.savedLocations = []
        }

        SharedStore.saveSettings(unit: unit, showUVRays: showUVRays, useApparentTemperature: useApparentTemperature)
        SharedStore.saveLocations(savedLocations)
    }
}

enum WeatherSource {
    case real
    case fake
    case demo
}

enum LoadState {
    case idle
    case loading
    case loaded
    case failed
}

struct FrejView: View {
    @State var now: Date = Date()
    @State var locationProvider = LocationProvider()
    @State var coordinate: CLLocationCoordinate2D?
    @State var weatherByLocation: [UUID: [Date: Weather]] = [:]
    @State var sunriseByLocation: [UUID: [NaiveDate: Date]] = [:]
    @State var sunsetByLocation: [UUID: [NaiveDate: Date]] = [:]
    @State var timeZoneByLocation: [UUID: TimeZone] = [:]
    @State var lastFetchedByLocation: [UUID: Date] = [:]
    @State var loadStateByLocation: [UUID: LoadState] = [:]
    @State var cancellableLocation: AnyCancellable?
    @State var loadedURL: String = ""
    @State var timeOfData: Date = Date.init(timeIntervalSince1970: 0)
    @State var currentLocation: String = ""
    @State var showUnitChooser = false
    @State var showSettings = false
    @State var gpsLocation: SavedLocation?
    @State var isLookingUpGPSName = false
    @State var dragOffset: CGFloat = 0
    @State var selectedDay: Int = 0
    @State var userSettings = UserSettings()
    @State var weatherSource: WeatherSource = .real

    var allLocations: [SavedLocation] {
        if let gps = gpsLocation {
            return [gps] + userSettings.savedLocations
        }
        return userSettings.savedLocations
    }

    var currentLocationData: SavedLocation? {
        let index = userSettings.selectedLocationIndex
        guard index >= 0 && index < allLocations.count else {
            return allLocations.first
        }
        return allLocations[index]
    }

    func weatherForLocation(_ id: UUID) -> [Date: Weather] {
        weatherByLocation[id] ?? [:]
    }

    func sunriseForLocation(_ id: UUID) -> [NaiveDate: Date] {
        sunriseByLocation[id] ?? [:]
    }

    func sunsetForLocation(_ id: UUID) -> [NaiveDate: Date] {
        sunsetByLocation[id] ?? [:]
    }

    func timeZoneForLocation(_ id: UUID) -> TimeZone {
        timeZoneByLocation[id] ?? .current
    }

    func loadStateForLocation(_ id: UUID) -> LoadState {
        loadStateByLocation[id] ?? .idle
    }

    // How often the clock hands move, in seconds. 0.05 gives a smooth second counter.
    let tickInterval = 10.0

    var body: some View {
        if showUnitChooser {
            VStack {
                Button(action: {
                    userSettings.unit = "C"
                    userSettings.hasChosenUnit = true
                    showUnitChooser = false
                }) {
                    Text("Celsius").font(Font.system(size: 40)).padding()
                }
                Button(action: {
                    userSettings.unit = "F"
                    userSettings.hasChosenUnit = true
                    showUnitChooser = false
                }) {
                    Text("Fahrenheit").font(Font.system(size: 40))
                }
            }.preferredColorScheme(ColorScheme.dark)
        }
        else {
            let calendar = Calendar.current
            let components = calendar.dateComponents([Calendar.Component.hour], from: now)
            let hour = components.hour!

            ZStack {
                VStack(spacing: 0) {
                    GeometryReader { (geometry) in
                        let size = geometry.size
                        let height = min(size.width * 0.9, abs(size.height / 2 - 25))

                        if allLocations.count > 1 {
                            let currentIndex = userSettings.selectedLocationIndex
                            let screenHeight = size.height

                            ZStack {
                                // Previous location (above)
                                if currentIndex > 0, let prevLocation = allLocations[safe: currentIndex - 1] {
                                    VStack(spacing: 0) {
#if !os(watchOS)
                                        Spacer()
                                        Text(prevLocation.name).font(Font.system(size: 25, weight: .semibold)).padding(.bottom, -10)
#endif
                                        Foo(
                                            weather: weatherForLocation(prevLocation.id),
                                            height: height,
                                            hour: hour,
                                            now: now,
                                            size: size,
                                            sunrise: sunriseForLocation(prevLocation.id),
                                            sunset: sunsetForLocation(prevLocation.id),
                                            unit: userSettings.unit,
                                            coordinate: prevLocation.coordinate,
                                            selectedDay: $selectedDay,
                                            showUVRays: userSettings.showUVRays,
                                            timeZone: timeZoneForLocation(prevLocation.id),
                                            useApparentTemperature: userSettings.useApparentTemperature,
                                            loadState: loadStateForLocation(prevLocation.id),
                                            onRetry: { fetchWeatherForLocation(prevLocation) }
                                        )
                                    }
                                    .offset(y: dragOffset - screenHeight)
                                }

                                // Current location
                                if let location = allLocations[safe: currentIndex] ?? allLocations.first {
                                    VStack(spacing: 0) {
#if !os(watchOS)
                                        Spacer()
                                        Text(location.name).font(Font.system(size: 25, weight: .semibold)).padding(.bottom, -10)
#endif
                                        Foo(
                                            weather: weatherForLocation(location.id),
                                            height: height,
                                            hour: hour,
                                            now: now,
                                            size: size,
                                            sunrise: sunriseForLocation(location.id),
                                            sunset: sunsetForLocation(location.id),
                                            unit: userSettings.unit,
                                            coordinate: location.coordinate,
                                            selectedDay: $selectedDay,
                                            showUVRays: userSettings.showUVRays,
                                            timeZone: timeZoneForLocation(location.id),
                                            useApparentTemperature: userSettings.useApparentTemperature,
                                            loadState: loadStateForLocation(location.id),
                                            onRetry: { fetchWeatherForLocation(location) }
                                        )
                                    }
                                    .offset(y: dragOffset)
                                }

                                // Next location (below)
                                if currentIndex < allLocations.count - 1, let nextLocation = allLocations[safe: currentIndex + 1] {
                                    VStack(spacing: 0) {    
#if !os(watchOS)
                                        Spacer()
                                        Text(nextLocation.name).font(Font.system(size: 25, weight: .semibold)).padding(.bottom, -10)
#endif
                                        Foo(
                                            weather: weatherForLocation(nextLocation.id),
                                            height: height,
                                            hour: hour,
                                            now: now,
                                            size: size,
                                            sunrise: sunriseForLocation(nextLocation.id),
                                            sunset: sunsetForLocation(nextLocation.id),
                                            unit: userSettings.unit,
                                            coordinate: nextLocation.coordinate,
                                            selectedDay: $selectedDay,
                                            showUVRays: userSettings.showUVRays,
                                            timeZone: timeZoneForLocation(nextLocation.id),
                                            useApparentTemperature: userSettings.useApparentTemperature,
                                            loadState: loadStateForLocation(nextLocation.id),
                                            onRetry: { fetchWeatherForLocation(nextLocation) }
                                        )
                                    }
                                    .offset(y: dragOffset + screenHeight)
                                }
                            }
                            .clipped()
                            #if !os(Android)
                            .contentShape(Rectangle())
                            #endif
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        let translation = value.translation.height
                                        let hasPrevious = currentIndex > 0
                                        let hasNext = currentIndex < allLocations.count - 1

                                        let newOffset: CGFloat
                                        if !hasPrevious && translation > 0 {
                                            newOffset = translation * 0.3
                                        } else if !hasNext && translation < 0 {
                                            newOffset = translation * 0.3
                                        } else {
                                            newOffset = translation
                                        }
                                        // Round to whole pixels to avoid sub-pixel jitter
                                        dragOffset = round(newOffset)
                                    }
                                    .onEnded { value in
                                        let threshold: CGFloat = 60
                                        let verticalMovement = value.translation.height

                                        withAnimation(.easeOut(duration: 0.25)) {
                                            if verticalMovement < -threshold && currentIndex < allLocations.count - 1 {
                                                dragOffset = -screenHeight
                                            } else if verticalMovement > threshold && currentIndex > 0 {
                                                dragOffset = screenHeight
                                            } else {
                                                dragOffset = 0
                                            }
                                        }

                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                            if verticalMovement < -threshold && userSettings.selectedLocationIndex < allLocations.count - 1 {
                                                userSettings.selectedLocationIndex += 1
                                            } else if verticalMovement > threshold && userSettings.selectedLocationIndex > 0 {
                                                userSettings.selectedLocationIndex -= 1
                                            }
                                            dragOffset = 0
                                        }
                                    }
                            )
                        } else if let location = allLocations.first {
                            VStack(spacing: 0) {
#if !os(watchOS)
                                Spacer()
                                Text(location.name).font(Font.system(size: 25, weight: .semibold)).padding(.bottom, -10)
#endif
                                Foo(
                                    weather: weatherForLocation(location.id),
                                    height: height,
                                    hour: hour,
                                    now: now,
                                    size: size,
                                    sunrise: sunriseForLocation(location.id),
                                    sunset: sunsetForLocation(location.id),
                                    unit: userSettings.unit,
                                    coordinate: location.coordinate,
                                    selectedDay: $selectedDay,
                                    showUVRays: userSettings.showUVRays,
                                    timeZone: timeZoneForLocation(location.id),
                                    useApparentTemperature: userSettings.useApparentTemperature,
                                    loadState: loadStateForLocation(location.id),
                                    onRetry: { fetchWeatherForLocation(location) }
                                )
                            }
                        } else {
                            VStack(spacing: 0) {
#if !os(watchOS)
                                Spacer()
                                Text(currentLocation).font(Font.system(size: 25, weight: .semibold)).padding(.bottom, -10)
#endif
                                Foo(
                                    weather: [:],
                                    height: height,
                                    hour: hour,
                                    now: now,
                                    size: size,
                                    sunrise: [:],
                                    sunset: [:],
                                    unit: userSettings.unit,
                                    coordinate: coordinate,
                                    selectedDay: $selectedDay,
                                    showUVRays: userSettings.showUVRays,
                                    useApparentTemperature: userSettings.useApparentTemperature
                                )
                            }
                        }
                    }
#if os(iOS)
                    .ignoresSafeArea(SafeAreaRegions.all, edges: .bottom)
#endif
                }

#if !os(watchOS)
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: { showSettings = true }) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.white.opacity(0.55))
                                .padding(12)
                                .background(Circle().fill(Color.black.opacity(0.5)))
                        }
                        .padding(.trailing, 0)
                        .padding(.bottom, 0)
                    }
                }
#endif
            }
            .preferredColorScheme(ColorScheme.dark)
            .onAppear {
                startLocationTracking()
                fetchWeather()
                fetchKnownLocations()
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(tickInterval * 1e9))
                    now = Date()
                    if now.distance(to: timeOfData) > 60 * 60 {
                        timeOfData = now
                        fetchWeather()
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(userSettings: userSettings, gpsLocation: $gpsLocation)
            }
            .environment(\.animatePrecipitation, userSettings.animatePrecipitation)
            .onChange(of: userSettings.savedLocations) { oldValue, newValue in
                // Fetch weather for any newly added locations
                let newLocations = newValue.filter { newLoc in
                    !oldValue.contains { $0.id == newLoc.id }
                }
                for location in newLocations {
                    fetchWeatherForLocation(location)
                }
            }
        }
    }
    
    // Kick off fetches for every location we already know about (the restored GPS
    // location plus saved locations), independent of a live GPS fix / reverse geocode.
    // Without this, nothing calls fetchWeatherForLocation on a cold launch with no
    // connectivity, so the loading/error states would never trigger.
    func fetchKnownLocations() {
        guard weatherSource == .real else { return }

        if gpsLocation == nil {
            gpsLocation = SharedStore.gpsLocation
        }
        if let gps = gpsLocation {
            fetchWeatherForLocation(gps)
        }
        for location in userSettings.savedLocations {
            fetchWeatherForLocation(location)
        }
    }

    func getWeather(hour: Int) -> Weather? {
        guard let date = Date().set(hour: hour) else {
            return nil
        }
        guard let locationId = currentLocationData?.id else {
            return nil
        }
        return weatherByLocation[locationId]?[date]
    }
    
    func fetchWeather() {
        // weatherFromSMI()
        switch self.weatherSource {
        case .fake:
            fakeWeather()
        case .real:
            weatherFromOpenMeteo()
        case .demo:
            demoWeather()
        }
    }
    
    func fakeWeather() {
        let now = Date()
        let fakeLocation = SavedLocation(name: "Test City", latitude: 59.33, longitude: 18.07, isGPS: true)
        self.gpsLocation = fakeLocation
        let id = fakeLocation.id

        var sunriseDict: [NaiveDate: Date] = [:]
        var sunsetDict: [NaiveDate: Date] = [:]
        var weatherDict: [Date: Weather] = [:]

        sunriseDict[now.getNaiveDate()] = now.set(hour: 6, minute: 20)
        sunsetDict[now.getNaiveDate()] = now.set(hour: 20, minute: 10)
        // AM
        weatherDict[now.set(hour:  0)!] = Weather(time: now.set(hour:  0)!, temperature:   1, weatherType:        .snow, rainMillimeter:  1, isDay: false)
        weatherDict[now.set(hour:  1)!] = Weather(time: now.set(hour:  1)!, temperature: -11, weatherType: .mainlyClear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  2)!] = Weather(time: now.set(hour:  2)!, temperature:  10, weatherType:       .clear, rainMillimeter:  1, isDay: false)
        weatherDict[now.set(hour:  3)!] = Weather(time: now.set(hour:  3)!, temperature:  15, weatherType:   .lightning, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  4)!] = Weather(time: now.set(hour:  4)!, temperature:  20, weatherType:   .lightning, rainMillimeter:  9, isDay: false)
        weatherDict[now.set(hour:  5)!] = Weather(time: now.set(hour:  5)!, temperature:  26, weatherType:       .cloud, rainMillimeter:100, isDay: false)
        weatherDict[now.set(hour:  6)!] = Weather(time: now.set(hour:  6)!, temperature:  27, weatherType:  .lightCloud, rainMillimeter:  1, isDay: false)
        weatherDict[now.set(hour:  7)!] = Weather(time: now.set(hour:  7)!, temperature:  32, weatherType:        .rain, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour:  8)!] = Weather(time: now.set(hour:  8)!, temperature:   8, weatherType:        .wind, rainMillimeter: 0, isDay:  true)
        weatherDict[now.set(hour:  9)!] = Weather(time: now.set(hour:  9)!, temperature:   9, weatherType:       .cloud, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 10)!] = Weather(time: now.set(hour: 10)!, temperature:  10, weatherType:   .lightning, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 11)!] = Weather(time: now.set(hour: 11)!, temperature:  11, weatherType:         .fog, rainMillimeter: 10, isDay:  true)
        // PM, with rain going from a trace to a cloudburst
        weatherDict[now.set(hour: 12)!] = Weather(time: now.set(hour: 12)!, temperature:  12, weatherType:         .fog, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 13)!] = Weather(time: now.set(hour: 13)!, temperature:  13, weatherType:   .rain, rainMillimeter: 0.1, isDay:  true)
        weatherDict[now.set(hour: 14)!] = Weather(time: now.set(hour: 14)!, temperature:  14, weatherType:       .rain, rainMillimeter: 0.5, isDay:  true)
        weatherDict[now.set(hour: 15)!] = Weather(time: now.set(hour: 15)!, temperature:  16, weatherType:  .rain, rainMillimeter:  2, isDay:  true)
        weatherDict[now.set(hour: 16)!] = Weather(time: now.set(hour: 16)!, temperature: -23, weatherType:  .rain, rainMillimeter: 5, isDay:  true)
        weatherDict[now.set(hour: 17)!] = Weather(time: now.set(hour: 17)!, temperature: -12, weatherType:  .rain, rainMillimeter:  15, isDay:  true)
        weatherDict[now.set(hour: 18)!] = Weather(time: now.set(hour: 18)!, temperature:  17, weatherType:        .rain, rainMillimeter: 40, isDay:  true)
        weatherDict[now.set(hour: 19)!] = Weather(time: now.set(hour: 19)!, temperature:  24, weatherType:       .cloud, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 20)!] = Weather(time: now.set(hour: 20)!, temperature:  35, weatherType:   .lightning, rainMillimeter:  1, isDay: false)
        weatherDict[now.set(hour: 21)!] = Weather(time: now.set(hour: 21)!, temperature:   1, weatherType:          .fog, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 22)!] = Weather(time: now.set(hour: 22)!, temperature:  10, weatherType:         .fog, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 23)!] = Weather(time: now.set(hour: 23)!, temperature:  13, weatherType:         .fog, rainMillimeter:  0, isDay: false)

        self.weatherByLocation[id] = weatherDict
        self.sunriseByLocation[id] = sunriseDict
        self.sunsetByLocation[id] = sunsetDict
    }

    func demoWeather() {
        let now = Date()
        let demoLocation = SavedLocation(name: "Demo City", latitude: 59.33, longitude: 18.07, isGPS: true)
        self.gpsLocation = demoLocation
        let id = demoLocation.id

        var sunriseDict: [NaiveDate: Date] = [:]
        var sunsetDict: [NaiveDate: Date] = [:]
        var weatherDict: [Date: Weather] = [:]

        sunriseDict[now.getNaiveDate()] = now.set(hour: 6, minute: 20)
        sunsetDict[now.getNaiveDate()] = now.set(hour: 19, minute: 30)
        // AM
        weatherDict[now.set(hour:  0)!] = Weather(time: now.set(hour:  0)!, temperature:   1, weatherType:        .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  1)!] = Weather(time: now.set(hour:  1)!, temperature:  -1, weatherType: .mainlyClear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  2)!] = Weather(time: now.set(hour:  2)!, temperature:  3, weatherType:       .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  3)!] = Weather(time: now.set(hour:  3)!, temperature:  7, weatherType:   .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  4)!] = Weather(time: now.set(hour:  4)!, temperature:  14, weatherType:   .lightCloud, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  5)!] = Weather(time: now.set(hour:  5)!, temperature:  18, weatherType:   .lightCloud, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour:  6)!] = Weather(time: now.set(hour:  6)!, temperature:  20, weatherType:  .lightCloud, rainMillimeter:  1, isDay: false)
        weatherDict[now.set(hour:  7)!] = Weather(time: now.set(hour:  7)!, temperature:  20, weatherType:        .rain, rainMillimeter:  5, isDay:  true)
        weatherDict[now.set(hour:  8)!] = Weather(time: now.set(hour:  8)!, temperature:  19, weatherType:        .rain, rainMillimeter: 10, isDay:  true)
        weatherDict[now.set(hour:  9)!] = Weather(time: now.set(hour:  9)!, temperature:  20, weatherType:       .rain, rainMillimeter:  1, isDay:  true)
        weatherDict[now.set(hour: 10)!] = Weather(time: now.set(hour: 10)!, temperature:  19, weatherType:   .lightCloud, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 11)!] = Weather(time: now.set(hour: 11)!, temperature:  17, weatherType:   .lightCloud, rainMillimeter: 0, isDay:  true)
        // PM
        weatherDict[now.set(hour: 12)!] = Weather(time: now.set(hour: 12)!, temperature:  23, weatherType:         .clear, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 13)!] = Weather(time: now.set(hour: 13)!, temperature:  25, weatherType:   .clear, rainMillimeter: 0, isDay:  true)
        weatherDict[now.set(hour: 14)!] = Weather(time: now.set(hour: 14)!, temperature:  24, weatherType:       .clear, rainMillimeter: 0, isDay:  true)
        weatherDict[now.set(hour: 15)!] = Weather(time: now.set(hour: 15)!, temperature:  27, weatherType:  .lightCloud, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 16)!] = Weather(time: now.set(hour: 16)!, temperature:  26, weatherType:  .lightCloud, rainMillimeter: 0, isDay:  true)
        weatherDict[now.set(hour: 17)!] = Weather(time: now.set(hour: 17)!, temperature:  32, weatherType:  .lightCloud, rainMillimeter:  0, isDay:  true)
        weatherDict[now.set(hour: 18)!] = Weather(time: now.set(hour: 18)!, temperature:  30, weatherType:        .wind, rainMillimeter: 0, isDay:  true)
        weatherDict[now.set(hour: 19)!] = Weather(time: now.set(hour: 19)!, temperature:  28, weatherType:       .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 20)!] = Weather(time: now.set(hour: 20)!, temperature:  23, weatherType:   .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 21)!] = Weather(time: now.set(hour: 21)!, temperature:  20, weatherType:          .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 22)!] = Weather(time: now.set(hour: 22)!, temperature:  16, weatherType:         .clear, rainMillimeter:  0, isDay: false)
        weatherDict[now.set(hour: 23)!] = Weather(time: now.set(hour: 23)!, temperature:  18, weatherType:         .clear, rainMillimeter:  0, isDay: false)

        self.weatherByLocation[id] = weatherDict
        self.sunriseByLocation[id] = sunriseDict
        self.sunsetByLocation[id] = sunsetDict
    }
    func startLocationTracking() {
        do {
            #if os(iOS)
            locationProvider.lm.allowsBackgroundLocationUpdates = false
            #endif
            try locationProvider.start()
        }
        catch {
            print("No location access.")
            locationProvider.requestAuthorization()
            do {
                try locationProvider.start()
            }
            catch {
            }
        }
    }
 
    func weatherFromOpenMeteo() {
        cancellableLocation = locationProvider.locationWillChange.sink { loc in
            coordinate = loc.coordinate

            let movedFar: Bool
            if let prev = self.gpsLocation {
                let prevLoc = CLLocation(latitude: prev.latitude, longitude: prev.longitude)
                movedFar = loc.distance(from: prevLoc) >= 1000
            } else {
                movedFar = true
            }

            // A location without a name yet, because looking it up failed (say the phone was offline), gets another try
            // at every fix, one lookup at a time, even without a move
            let needsName = !movedFar && self.gpsLocation?.name.isEmpty == true && !self.isLookingUpGPSName
            guard movedFar || needsName else { return }

            // Reuse the existing GPS UUID so per-location caches survive across updates.
            let id = self.gpsLocation?.id ?? UUID()

            if movedFar {
                // Persist the new coordinates, clear the cache, and refetch immediately
                // — before (and independent of) the reverse geocode. Reverse geocoding
                // is slow, rate-limited, and often fails in the background, which is
                // exactly when a significant location change happens. Gating the refresh
                // on it would leave the widget stuck on stale data for the old location.
                // The successful fetch calls WidgetReloader.reload(), so the widget
                // refreshes as soon as fresh weather for the new location arrives. The
                // name carries over from the previous fix until the geocode refines it.
                let newGPSLocation = SavedLocation(
                    id: id,
                    name: self.gpsLocation?.name ?? "",
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude,
                    isGPS: true
                )
                self.gpsLocation = newGPSLocation
                SharedStore.saveGPSLocation(newGPSLocation)
                self.lastFetchedByLocation[id] = nil

                self.fetchWeatherForLocation(newGPSLocation)

                for location in self.userSettings.savedLocations {
                    self.fetchWeatherForLocation(location)
                }
            }

            // The coordinates the weather is for: the new ones after a move, otherwise the saved ones
            let saved = self.gpsLocation!
            self.isLookingUpGPSName = true
            let geocoder = CLGeocoder()
            geocoder.reverseGeocodeLocation(loc) { (placemarks, error) in
                self.isLookingUpGPSName = false
                guard error == nil, let firstLocation = placemarks?.first else { return }
                let locationName = firstLocation.locality ?? ""
                currentLocation = locationName

                // Update just the display name, keeping the coordinates already saved.
                // Persist to the shared store and nudge the widget so it picks up the
                // new location name.
                let named = SavedLocation(
                    id: id,
                    name: locationName,
                    latitude: saved.latitude,
                    longitude: saved.longitude,
                    isGPS: true
                )
                self.gpsLocation = named
                SharedStore.saveGPSLocation(named)
                WidgetReloader.reload()

                if firstLocation.country ?? "unknown" == "United States" && !userSettings.hasChosenUnit {
                    showUnitChooser = true
                }
            }
        }
    }

    func fetchWeatherForLocation(_ location: SavedLocation) {
        // Check cache (1 hour)
        if let lastFetched = lastFetchedByLocation[location.id],
           Date().timeIntervalSince(lastFetched) < 3600 {
            return
        }

        DispatchQueue.main.async {
            self.loadStateByLocation[location.id] = .loading

            // Rounded to about a kilometer, which is as fine as the forecast models get, so where exactly the phone is
            // doesn't leave it
            let latitude = (location.latitude * 100).rounded() / 100
            let longitude = (location.longitude * 100).rounded() / 100
            let s = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&hourly=temperature_2m,apparent_temperature,precipitation,weathercode,cloudcover,windspeed_10m,uv_index&past_days=1&daily=sunrise,sunset&timezone=auto&timeformat=unixtime"

            guard let url = URL(string: s) else {
                self.loadStateByLocation[location.id] = .failed
                return
            }

            print("getting weather for \(location.name): \(url)")
            let request = URLRequest(url: url)
            let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
                var snapshot: WeatherSnapshot? = nil
                if error == nil,
                   let data = data,
                   (response as? HTTPURLResponse).map({ $0.statusCode == 200 }) ?? true {
                    snapshot = decodeOpenMeteoResponse(data)
                }

                DispatchQueue.main.async {
                    // The GPS location keeps its id when it moves, so a slow response for where we used to be
                    // must not overwrite the weather for where we are now. The fetch for the new position handles it.
                    if location.isGPS, let gps = self.gpsLocation,
                       gps.latitude != location.latitude || gps.longitude != location.longitude {
                        return
                    }
                    if let snapshot = snapshot, let data = data {
                        print("Parsed for \(location.name)!")
                        SharedStore.saveWeatherJSON(data, for: location.id)
                        self.weatherByLocation[location.id] = snapshot.weather
                        self.sunriseByLocation[location.id] = snapshot.sunrise
                        self.sunsetByLocation[location.id] = snapshot.sunset
                        self.timeZoneByLocation[location.id] = snapshot.timeZone
                        self.lastFetchedByLocation[location.id] = Date()
                        self.loadStateByLocation[location.id] = .loaded
                        WidgetReloader.reload()
                    } else {
                        self.loadStateByLocation[location.id] = .failed
                    }
                }
            }
            task.resume()
        }
    }
}


#if !os(Android)
struct Previews_FrejView_Previews: PreviewProvider {
    static var previews: some View {
        FrejView(weatherSource: .fake)
    }
}
#endif
