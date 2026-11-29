import CoreLocation
import MapKit
import SwiftUI

/// All location work is initiated by the wearer and limited to the foreground.
final class FieldLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var fix: CLLocation?
    @Published private(set) var heading: Double?
    @Published private(set) var message = ""
    private let manager = CLLocationManager()
    private enum Request { case fix, heading }
    private var requested: Request?
    private var running = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.headingFilter = 4
    }

    func start(compass: Bool) {
        stop()
        if compass && !CLLocationManager.headingAvailable() {
            message = "Compass unavailable on this device."
            return
        }
        requested = compass ? .heading : .fix
        updateAuthorization()
    }

    func stop() {
        requested = nil
        running = false
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
        heading = nil
        message = ""
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted { fix = nil }
        if requested != nil { updateAuthorization() }
    }

    private func updateAuthorization() {
        guard let requested else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            message = "Allow location to take a reading."
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            guard !running else { return }
            running = true
            if requested == .heading {
                message = "Waiting for compass…"
                manager.startUpdatingHeading()
            } else {
                message = "Finding your position…"
                manager.requestLocation()
            }
        default:
            stop()
            message = "Location access is off. Review Location Services in Settings."
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard requested == .fix else { return }
        stop()
        guard let last = locations.last, last.horizontalAccuracy >= 0,
              abs(last.timestamp.timeIntervalSinceNow) < 120 else {
            message = "No recent fix. Try again outdoors."
            return
        }
        fix = last
        message = "Fix ±\(Int(last.horizontalAccuracy.rounded())) m"
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard requested == .heading else { return }
        guard newHeading.headingAccuracy >= 0 else {
            heading = nil
            message = "Waiting for a reliable reading…"
            return
        }
        heading = newHeading.magneticHeading
        message = "Magnetic north"
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard requested != nil else { return }
        stop()
        message = "Reading unavailable. Try again."
    }
}

struct PipGoMapModule: View {
    let section: String
    @StateObject private var location = FieldLocation()
    @Environment(\.scenePhase) private var phase
    @AppStorage("pipgo.map.pin.name") private var pinName = ""
    @AppStorage("pipgo.map.pin.lat") private var latitude = 0.0
    @AppStorage("pipgo.map.pin.lon") private var longitude = 0.0
    /// Directions requested within the last 90 minutes: STATUS shows the navigating animation.
    @AppStorage("pipgo.map.navigatingUntil") private var navigatingUntil = 0.0
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: .init(latitude: 20, longitude: 0), span: .init(latitudeDelta: 130, longitudeDelta: 300)))
    @State private var searching = false
    @State private var exploring = false
    @State private var launchError = false
    private var pin: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            switch section.uppercased() {
            case "COMPASS":
                CompassDial(degrees: location.heading)
                control("compass.drawing", location.heading == nil ? "Read heading" : "Stop compass") {
                    if location.heading == nil { location.start(compass: true) } else { location.stop() }
                }
            case "LOCAL":
                if let fix = location.fix {
                    Text(String(format: "%.4f°, %.4f°", fix.coordinate.latitude, fix.coordinate.longitude))
                        .accessibilityLabel("Last position, \(fix.coordinate.latitude), \(fix.coordinate.longitude)")
                    Text(fix.timestamp, style: .time).font(.caption2)
                }
                control("location", "Locate me") { location.start(compass: false) }
                control("magnifyingglass", "Find a destination") { searching = true }
                if !pinName.isEmpty { destination }
                else { control("map", "Open Apple Maps") { openMaps(nil) } }
            default:
                Button { exploring = true } label: {
                    appleMap(interactive: false)
                        .allowsHitTesting(false).frame(height: 66)
                }
                .buttonStyle(.plain).accessibilityLabel("Explore Apple map")
                control("location", "Center on me") { location.start(compass: false) }
                control("mappin", "Set destination") { searching = true }
                if !pinName.isEmpty { destination }
                else { control("map", "Open Apple Maps") { openMaps(nil) } }
            }
            if !location.message.isEmpty { Text(location.message).font(.caption2) }
            if launchError { Text("Apple Maps could not open.").font(.caption2) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: section) { _, _ in location.stop(); launchError = false }
        .onChange(of: phase) { _, next in
            if next == .background || (next == .inactive && location.heading != nil) { location.stop() }
        }
        .onDisappear { location.stop() }
        .onAppear {
            if !pinName.isEmpty { center(on: pin) }
        }
        .onChange(of: location.fix?.timestamp) { _, _ in
            if let fix = location.fix { center(on: fix.coordinate) }
        }
        .sheet(isPresented: $exploring) { PipGoSheet { appleMap(interactive: true) } }
        .sheet(isPresented: $searching) { PipGoSheet {
            AppleMapsDestination(onSelect: { item in
                let selected = item.placemark.coordinate
                latitude = selected.latitude
                longitude = selected.longitude
                pinName = item.name ?? "Destination"
                center(on: selected)
                launchError = false
                searching = false
            }, region: location.fix.map { region(around: $0.coordinate) })
        } }
    }

    private var destination: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(pinName).font(.caption.bold())
            control("figure.walk", "Directions in Maps") {
                let item = MKMapItem(placemark: MKPlacemark(coordinate: pin))
                item.name = pinName
                openMaps(item)
                if !launchError { navigatingUntil = Date.now.addingTimeInterval(90 * 60).timeIntervalSince1970 }
            }
            control("xmark", "Clear destination") { pinName = ""; launchError = false; navigatingUntil = 0 }
        }
    }

    private func appleMap(interactive: Bool) -> some View {
        Map(position: $camera, interactionModes: interactive ? .all : []) {
            if let fix = location.fix {
                Annotation("Last fix", coordinate: fix.coordinate) {
                    Image(systemName: "location.circle.fill")
                        .foregroundStyle(PipGoDesignSystem.screen, PipGoDesignSystem.phosphor)
                }
            }
            if !pinName.isEmpty { Marker(pinName, coordinate: pin).tint(PipGoDesignSystem.phosphor) }
        }
        .mapStyle(.standard).environment(\.colorScheme, .dark)
    }

    private func control(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func region(around coordinate: CLLocationCoordinate2D) -> MKCoordinateRegion {
        .init(center: coordinate, latitudinalMeters: 2400, longitudinalMeters: 2400)
    }
    private func center(on coordinate: CLLocationCoordinate2D) { camera = .region(region(around: coordinate)) }
    private func openMaps(_ item: MKMapItem?) {
        let options = item == nil ? nil : [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]
        launchError = !(item ?? .forCurrentLocation()).openInMaps(launchOptions: options)
    }
}

private struct CompassDial: View {
    let degrees: Double?
    private var label: String {
        guard let degrees else { return "—°" }
        let name = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Int((degrees / 45).rounded()) % 8]
        return "\(Int(degrees.rounded()) % 360)° \(name)"
    }

    var body: some View {
        HStack {
            ZStack {
                Circle().strokeBorder(PipGoDesignSystem.phosphorDim)
                ForEach(0..<16) { i in
                    Rectangle().fill(PipGoDesignSystem.phosphorDim)
                        .frame(width: 1, height: i.isMultiple(of: 4) ? 6 : 3)
                        .offset(y: -24).rotationEffect(.degrees(Double(i) * 22.5))
                }
                if let degrees {
                    Image(systemName: "arrow.up").rotationEffect(.degrees(-degrees))
                }
            }.frame(width: 56, height: 56).accessibilityHidden(true)
            Text(label).font(.system(.title3, design: .monospaced).bold()).monospacedDigit()
        }.accessibilityLabel("Magnetic heading \(label)")
    }
}
