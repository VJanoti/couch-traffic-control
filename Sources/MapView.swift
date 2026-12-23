import MapKit
import SwiftUI

/// A request for the map to show a region. Every new request has a different id.
struct MapFrame: Equatable {
    var region: MKCoordinateRegion
    let id = UUID()
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
}

/// Native map that draws the sector of the view itself, with the icons on a layer on top.
/// The icons are not annotations because a single one on the map is enough to make street names and signs flicker.
struct MapView: NSViewRepresentable {
    let window: SkyWindow
    let aircraft: [Aircraft]
    let wants: (Aircraft) -> Bool
    let frame: MapFrame
    let marking: Bool
    let onClick: (Coordinate) -> Void
    let selected: String?
    let onSelect: (String) -> Void

    func makeCoordinator() -> MapPainter { MapPainter() }

    func makeNSView(context: Context) -> MKMapView {
        let m = MKMapView()
        m.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .flat)
        m.isRotateEnabled = false
        m.isPitchEnabled = false
        m.showsZoomControls = true
        m.showsScale = true
        m.delegate = context.coordinator
        let click = NSClickGestureRecognizer(target: context.coordinator, action: #selector(MapPainter.clicked))
        click.delaysPrimaryMouseButtonEvents = false
        m.addGestureRecognizer(click)
        let icons = context.coordinator.icons
        icons.frame = m.bounds
        icons.autoresizingMask = [.width, .height]
        icons.map = m
        m.addSubview(icons)
        #if SNAPSHOT
        Snapshot.prepare(m)
        #endif
        return m
    }

    func updateNSView(_ m: MKMapView, context: Context) {
        let p = context.coordinator
        p.onClick = onClick
        p.onSelect = onSelect
        p.marking = marking
        p.show(frame, m)
        p.paint(window, m)
        p.paint(aircraft, window, wants, selected)
    }
}

@MainActor final class MapPainter: NSObject, MKMapViewDelegate {
    var onClick: (Coordinate) -> Void = { _ in }
    var onSelect: (String) -> Void = { _ in }
    var marking = false
    private var frame: MapFrame?
    private var window: SkyWindow?
    private var sector: MKPolygon?
    let icons = IconLayer()

    @objc func clicked(_ g: NSClickGestureRecognizer) {
        guard let m = g.view as? MKMapView else { return }
        guard marking else {
            if let id = icons.aircraft(at: g.location(in: icons)) { onSelect(id) }
            return
        }
        let c = m.convert(g.location(in: m), toCoordinateFrom: m)
        onClick(Coordinate(lat: c.latitude, lon: c.longitude))
    }

    func show(_ f: MapFrame, _ m: MKMapView) {
        guard f != frame else { return }
        m.setRegion(f.region, animated: frame != nil)
        frame = f
    }

    func paint(_ w: SkyWindow, _ m: MKMapView) {
        guard w != window else { return }
        window = w
        guard let p = w.location else {
            if let s = sector { m.removeOverlay(s); sector = nil }
            icons.remove("window")
            return
        }
        let arc = (0...60).map { Geo.destination(p, heading: w.heading + w.width * (Double($0) / 60 - 0.5), meters: w.rangeKm * 1000).clLocation }
        let new = MKPolygon(coordinates: [p.clLocation] + arc, count: arc.count + 1)
        // The new one goes in before the old one leaves, so the sector never disappears.
        m.addOverlay(new, level: .aboveLabels)
        if let s = sector { m.removeOverlay(s) }
        sector = new
        icons.put("window", p.clLocation, Icon(kind: .window, label: "Your window"))
    }

    func paint(_ aircraft: [Aircraft], _ w: SkyWindow, _ wants: (Aircraft) -> Bool, _ selected: String?) {
        icons.keep(Set(aircraft.map(\.id)).union(["window"]))
        for a in aircraft {
            let giant = a.is747 || a.isA380
            let inView = w.sighting(a).map(w.sees) ?? false
            icons.put(a.id, a.location.clLocation, Icon(kind: giant ? .giant : inView ? .inView : .regular,
                                                        label: giant || (inView && wants(a)) || a.id == selected ? Phrases.name(a) : "",
                                                        heading: Int(((a.track ?? 0) / 5).rounded()) * 5, selected: a.id == selected))
        }
    }

    /// Called on every frame while the map moves.
    func mapViewDidChangeVisibleRegion(_ m: MKMapView) { icons.reposition() }

    func mapView(_ m: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        #if SNAPSHOT
        if let r = Snapshot.renderer(overlay) { return r }
        #endif
        let r = MKPolygonRenderer(overlay: overlay)
        r.fillColor = NSColor(red: 0.55, green: 0.68, blue: 0.80, alpha: 0.28)
        r.strokeColor = NSColor.white.withAlphaComponent(0.75)
        r.lineWidth = 1.5
        return r
    }
}

/// Icons over the map, each one in a CALayer pinned to a coordinate.
@MainActor final class IconLayer: NSView {
    weak var map: MKMapView?
    private var items: [String: (layer: CALayer, coordinate: CLLocationCoordinate2D, icon: Icon)] = [:]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    /// Clicks and gestures go straight through to the map.
    override func hitTest(_ p: NSPoint) -> NSView? { nil }

    /// The aircraft closest to the click, counting both the icon and its label.
    func aircraft(at p: NSPoint) -> String? {
        func distance(_ l: CALayer) -> CGFloat { hypot(l.position.x - p.x, l.position.y - p.y) }
        return items.filter { id, i in
            id != "window" && (distance(i.layer) <= 18 || (!i.icon.label.isEmpty && i.layer.frame.contains(p)))
        }.min { distance($0.value.layer) < distance($1.value.layer) }?.key
    }

    override func layout() {
        super.layout()
        reposition()
    }

    func put(_ id: String, _ c: CLLocationCoordinate2D, _ icon: Icon) {
        withoutAnimation {
            let l = items[id]?.layer ?? CALayer()
            if items[id]?.icon != icon {
                let scale = window?.backingScaleFactor ?? 2, i = icon.image
                l.bounds = CGRect(origin: .zero, size: i.size)
                l.contentsScale = scale
                l.contents = i.layerContents(forContentsScale: scale)
                l.zPosition = icon.selected ? 2 : icon.kind == .regular ? 0 : 1
            }
            if l.superlayer == nil { layer?.addSublayer(l) }
            items[id] = (l, c, icon)
            place(l, c)
        }
    }

    func remove(_ id: String) { items.removeValue(forKey: id)?.layer.removeFromSuperlayer() }

    func keep(_ ids: Set<String>) { items.keys.filter { !ids.contains($0) }.forEach(remove) }

    func reposition() { withoutAnimation { items.values.forEach { place($0.layer, $0.coordinate) } } }

    private func place(_ l: CALayer, _ c: CLLocationCoordinate2D) {
        guard let map else { return }
        l.position = map.convert(c, toPointTo: self)
    }

    private func withoutAnimation(_ f: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        f()
        CATransaction.commit()
    }
}

/// Icon with its label below, in a single image.
struct Icon: Hashable {
    enum Kind { case window, giant, inView, regular }
    var kind: Kind
    var label = ""
    var heading = 0
    var selected = false

    @MainActor private static var ready: [Icon: NSImage] = [:]

    @MainActor var image: NSImage {
        if let i = Self.ready[self] { return i }
        if Self.ready.count > 600 { Self.ready = [:] }
        let i = draw()
        Self.ready[self] = i
        return i
    }

    private func draw() -> NSImage {
        let radius: CGFloat = kind == .giant ? 17 : 11
        let shadow = NSShadow()
        shadow.shadowColor = .black
        shadow.shadowBlurRadius = 3
        let text = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.white, .shadow: shadow])
        let t = label.isEmpty ? .zero : text.size()
        // The center of the image is the point on the map, so the top gets the same space the label takes below.
        let size = NSSize(width: max(radius * 2, t.width + 6), height: radius * 2 + t.height * 2)
        return NSImage(size: size, flipped: false) { r in
            let c = NSPoint(x: r.midX, y: r.midY)
            text.draw(at: NSPoint(x: c.x - t.width / 2, y: c.y - radius - t.height + 2))
            if selected {
                let ring = NSBezierPath(ovalIn: NSRect(x: c.x - radius + 1, y: c.y - radius + 1, width: radius * 2 - 2, height: radius * 2 - 2))
                NSColor.white.setStroke()
                ring.lineWidth = 1.5
                ring.stroke()
            }
            if kind == .window {
                let dot = NSBezierPath(ovalIn: NSRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12))
                #if SNAPSHOT
                NSColor(red: 1, green: 0, blue: 1, alpha: 1).setFill()
                #else
                NSColor.white.setFill()
                #endif
                dot.fill()
                NSColor(red: 0.2, green: 0.32, blue: 0.44, alpha: 1).setStroke()
                dot.lineWidth = 3
                dot.stroke()
                return true
            }
            let color = kind == .giant ? NSColor(red: 0.93, green: 0.80, blue: 0.52, alpha: 1) : NSColor.white.withAlphaComponent(kind == .inView ? 1 : 0.92)
            let configuration = NSImage.SymbolConfiguration(pointSize: kind == .giant ? 24 : 13, weight: kind == .giant ? .bold : .regular).applying(.init(paletteColors: [color]))
            guard let plane = NSImage(systemSymbolName: "airplane", accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else { return true }
            shadow.set()
            let turn = NSAffineTransform()
            turn.translateX(by: c.x, yBy: c.y)
            turn.rotate(byDegrees: CGFloat(90 - heading))
            turn.concat()
            plane.draw(in: NSRect(x: -plane.size.width / 2, y: -plane.size.height / 2, width: plane.size.width, height: plane.size.height))
            return true
        }
    }
}

extension Coordinate {
    var clLocation: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}
