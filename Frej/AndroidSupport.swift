// Android stand-ins for the Apple APIs Frej uses that Skip doesn't provide: CoreLocation, the bit of Combine used to
// listen for locations, TimelineView, color literals, and reading a Color's components. Only compiled by Package.swift.
//
// Location and geocoding go to FrejLocation and FrejGeocoder in Frej/Skip/AndroidLocation.kt, through the transpiled
// AndroidPlatform at the bottom.
#if os(Android)
import Foundation
import SwiftUI

// MARK: CoreLocation

struct CLLocationCoordinate2D: Equatable, Hashable {
    var latitude: Double
    var longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

struct CLLocation: Hashable {
    let coordinate: CLLocationCoordinate2D

    init(latitude: Double, longitude: Double) {
        coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    // Meters along the earth's surface
    func distance(from other: CLLocation) -> Double {
        let lat1 = coordinate.latitude * .pi / 180
        let lat2 = other.coordinate.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (other.coordinate.longitude - coordinate.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * 6_371_000 * asin(min(1, sqrt(h)))
    }
}

struct CLPlacemark: Hashable, Decodable {
    let name: String?
    let locality: String?
    let administrativeArea: String?
    let country: String?
    let latitude: Double
    let longitude: Double

    var location: CLLocation? { CLLocation(latitude: latitude, longitude: longitude) }
}

struct GeocodingError: Error {
}

final class CLGeocoder {
    func reverseGeocodeLocation(_ location: CLLocation, completionHandler: @escaping ([CLPlacemark]?, Error?) -> Void) {
        AndroidPlatform.reverseGeocode(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude) { json in
            Self.complete(json, completionHandler)
        }
    }

    func geocodeAddressString(_ address: String, completionHandler: @escaping ([CLPlacemark]?, Error?) -> Void) {
        AndroidPlatform.geocode(query: address) { json in
            Self.complete(json, completionHandler)
        }
    }

    // FrejGeocoder answers with a JSON array of placemarks, or an empty string when it failed
    private static func complete(_ json: String, _ completionHandler: @escaping ([CLPlacemark]?, Error?) -> Void) {
        guard let placemarks = try? JSONDecoder().decode([CLPlacemark].self, from: Data(json.utf8)) else {
            completionHandler(nil, GeocodingError())
            return
        }
        completionHandler(placemarks.isEmpty ? nil : placemarks, placemarks.isEmpty ? GeocodingError() : nil)
    }
}

// MARK: Combine

final class AnyCancellable {
    private let onCancel: () -> Void

    init(_ cancel: @escaping () -> Void) {
        onCancel = cancel
    }

    func cancel() {
        onCancel()
    }

    deinit {
        onCancel()
    }
}

final class LocationSubject {
    private var subscribers: [UUID: (CLLocation) -> Void] = [:]

    func sink(receiveValue: @escaping (CLLocation) -> Void) -> AnyCancellable {
        let id = UUID()
        subscribers[id] = receiveValue
        return AnyCancellable { [weak self] in
            self?.subscribers[id] = nil
        }
    }

    func send(_ location: CLLocation) {
        for subscriber in subscribers.values {
            subscriber(location)
        }
    }
}

// The part of LocationProvider.swift that FrejView uses
final class LocationProvider {
    let locationWillChange = LocationSubject()
    private var started = false

    func start() throws {
        guard !started else { return }
        started = true
        AndroidPlatform.startLocationUpdates { [weak self] latitude, longitude in
            self?.locationWillChange.send(CLLocation(latitude: latitude, longitude: longitude))
        }
    }

    func requestAuthorization() {
    }
}

// MARK: TimelineView

struct AnimationTimelineSchedule {
    let minimumInterval: Double
    let paused: Bool

    static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule {
        AnimationTimelineSchedule(minimumInterval: minimumInterval ?? 1.0 / 60, paused: paused)
    }
}

// Not nested in TimelineView like SwiftUI's, so the content closure's parameter type doesn't depend on the Content type
// being inferred from it
struct TimelineViewContext {
    let date: Date
}

// Redraws its content every `minimumInterval` seconds unless paused
struct TimelineView<Content: View>: View {
    let schedule: AnimationTimelineSchedule
    let content: (TimelineViewContext) -> Content
    @State var date = Date()

    init(_ schedule: AnimationTimelineSchedule, @ViewBuilder content: @escaping (TimelineViewContext) -> Content) {
        self.schedule = schedule
        self.content = content
    }

    var body: some View {
        content(TimelineViewContext(date: date))
            .task(id: schedule.paused) {
                guard !schedule.paused else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(schedule.minimumInterval * 1e9))
                    date = Date()
                }
            }
    }
}

// MARK: Colors

// #colorLiteral is a UIColor on iOS, here it's a Color
typealias _ColorLiteralType = Color

extension Color: @retroactive _ExpressibleByColorLiteral {
    public init(_colorLiteralRed red: Float, green: Float, blue: Float, alpha: Float) {
        self.init(.sRGB, red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha))
    }
}

extension Color {
    init(_ color: Color) {
        self = color
    }
}

// The named colors as they are in dark mode on iOS, which Frej always uses
private let namedColorComponents: [String: (Double, Double, Double, Double)] = [
    "red": (1, 0.271, 0.227, 1),
    "orange": (1, 0.624, 0.039, 1),
    "yellow": (1, 0.839, 0.039, 1),
    "green": (0.188, 0.820, 0.345, 1),
    "mint": (0.388, 0.902, 0.886, 1),
    "teal": (0.251, 0.784, 0.878, 1),
    "cyan": (0.392, 0.824, 1, 1),
    "blue": (0.039, 0.518, 1, 1),
    "indigo": (0.369, 0.361, 0.902, 1),
    "purple": (0.749, 0.353, 0.949, 1),
    "pink": (1, 0.216, 0.373, 1),
    "brown": (0.675, 0.557, 0.408, 1),
    "gray": (0.557, 0.557, 0.576, 1),
    "white": (1, 1, 1, 1),
    "black": (0, 0, 0, 1),
    "clear": (0, 0, 0, 0),
    "primary": (1, 1, 1, 1),
    "secondary": (0.922, 0.922, 0.961, 0.6),
    "systemBackground": (0, 0, 0, 1),
]

// The sRGB components of a Color. Skip's Color doesn't expose them, so they are read from its stored description:
// `spec`, which has a `type` (a named color or one made from components) and an `opacity` on top of it.
func colorComponents(_ color: Color) -> (red: Double, green: Double, blue: Double, alpha: Double) {
    guard let spec = Mirror(reflecting: color).descendant("spec") else { return (0, 0, 0, 1) }
    let opacity = Mirror(reflecting: spec).descendant("opacity") as? Double ?? 1
    guard let type = Mirror(reflecting: spec).descendant("type") else { return (0, 0, 0, opacity) }
    var (r, g, b, a) = colorTypeComponents(type)
    a *= opacity
    return (r, g, b, a)
}

private func colorTypeComponents(_ type: Any) -> (Double, Double, Double, Double) {
    guard let payload = Mirror(reflecting: type).children.first else {
        return namedColorComponents[String(describing: type)] ?? (0, 0, 0, 1)
    }
    let values = Mirror(reflecting: payload.value).children.compactMap { $0.value as? Double }
    switch (payload.label, values.count) {
    case ("rgb", 4):
        return (values[0], values[1], values[2], values[3])
    case ("w", 2):
        return (values[0], values[0], values[0], values[1])
    case ("hsb", 4):
        let (h, s, v) = (values[0], values[1], values[2])
        let i = Int(floor(h * 6)) % 6
        let f = h * 6 - floor(h * 6)
        let p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        let rgb = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][(i + 6) % 6]
        return (rgb.0, rgb.1, rgb.2, values[3])
    default:
        return (0, 0, 0, 1)
    }
}
#endif

#if SKIP
/// Transpiled to Kotlin by Skip, so it can call FrejLocation and FrejGeocoder in AndroidLocation.kt.
final class AndroidPlatform {
    static func startLocationUpdates(onLocation: @escaping (Double, Double) -> Void) {
        FrejLocation.start(onLocation)
    }

    static func geocode(query: String, onResult: @escaping (String) -> Void) {
        FrejGeocoder.search(query, onResult)
    }

    static func reverseGeocode(latitude: Double, longitude: Double, onResult: @escaping (String) -> Void) {
        FrejGeocoder.reverse(latitude, longitude, onResult)
    }
}
#endif
