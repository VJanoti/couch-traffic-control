import Foundation

var failures = 0
func check(_ name: String, _ ok: Bool, _ extra: Any = "") {
    print(ok ? "ok    " : "FAILED", name, ok ? "" : extra)
    if !ok { failures += 1 }
}
func near(_ a: Double, _ b: Double, _ tolerance: Double) -> Bool { abs(a - b) <= tolerance }

// Geometry
let gru = Coordinate(lat: -23.4356, lon: -46.4731), cgh = Coordinate(lat: -23.6261, lon: -46.6564)
check("GRU-CGH distance is ~28 km", near(Geo.distance(gru, cgh), 28_200, 500), Geo.distance(gru, cgh))
check("GRU-CGH azimuth is ~221°", near(Geo.azimuth(from: gru, to: cgh), 221.4, 1), Geo.azimuth(from: gru, to: cgh))
let out = Geo.destination(gru, heading: 73, meters: 40_000)
check("destination and distance agree", near(Geo.distance(gru, out), 40_000, 1))
check("destination and azimuth agree", near(Geo.azimuth(from: gru, to: out), 73, 0.01))
check("difference crosses north", near(Geo.difference(10, 350), 20, 1e-9) && near(Geo.difference(350, 10), -20, 1e-9))
let v = Geo.sighting(from: gru, altitude: 800, to: Geo.destination(gru, heading: 0, meters: 10_000), targetAltitude: 10_800)
check("45° of elevation at 10 km", near(v.elevation, 45, 0.1), v)

// Magnetic north, from the test values NOAA publishes with the model
for (year, km, lat, lon, expected) in [(2025.0, 28.0, 89.0, -121.0, -99.77), (2025, 48, 80, -96, -29.91), (2025, 65, 43, 93, 0.50)] {
    let d = Magnetism.declination(at: Coordinate(lat: lat, lon: lon), year: year, altitudeKm: km)
    check("declination at \(lat), \(lon)", near(d, expected, 0.01), d)
}
for (city, lat, lon, expected) in [("São Paulo", -23.55, -46.63, -21.9), ("London", 51.5, -0.1, 1.3), ("New York", 40.7, -74.0, -12.5), ("Tokyo", 35.6, 139.7, -7.9), ("Sydney", -33.9, 151.2, 12.8)] {
    let d = Magnetism.declination(at: Coordinate(lat: lat, lon: lon), year: 2026.98)
    check("declination in \(city)", near(d, expected, 0.1), d)
}

// A window facing north; the aircraft flies from west to east 10 km to the north, at 250 m/s. The same has to hold anywhere.
func jumbo(_ p: Coordinate, track: Double?, altitude: Double = 5_800, age: Double = 0) -> Aircraft {
    Aircraft(id: "x", callsign: "UAE261", registration: "A6", type: "A388", location: p, altitude: altitude,
             speed: track == nil ? nil : 250, track: track, verticalRate: 0, age: age)
}
for (city, home) in [("São Paulo", gru), ("London", Coordinate(lat: 51.5, lon: -0.1)), ("Quito", Coordinate(lat: -0.2, lon: -78.5)), ("Fiji, on the date line", Coordinate(lat: -17.7, lon: 179.9))] {
    var w = SkyWindow(); w.location = home; w.width = 90
    let from = Geo.destination(Geo.destination(home, heading: 0, meters: 10_000), heading: 270, meters: 60_000)
    let p = w.pass(of: jumbo(from, track: 90), horizon: 600)
    check("in \(city), enters in ~200 s for ~80 s", p.map { near($0.entersIn, 200, 6) && near($0.duration, 80, 5) } ?? false, p as Any)
}
var w = SkyWindow(); w.location = gru; w.heading = 0; w.width = 90
let base = Geo.destination(gru, heading: 0, meters: 10_000)
let coming = jumbo(Geo.destination(base, heading: 270, meters: 60_000), track: 90)
let p = w.pass(of: coming, horizon: 600)
check("enters on the left and leaves on the right", p.map { Phrases.side($0.atEntry.azimuth, w) == "on the left" && Phrases.side($0.atExit.azimuth, w) == "on the right" } ?? false)
check("an old position brings the arrival forward", w.pass(of: jumbo(coming.location, track: 90, age: 20), horizon: 600).map { near($0.entersIn, 180, 5) } ?? false)
check("flying away: no alert", w.pass(of: jumbo(coming.location, track: 270), horizon: 600) == nil)
check("beyond the alert horizon", w.pass(of: coming, horizon: 120) == nil)
check("behind the window: no alert", { var s = w; s.heading = 180; return s.pass(of: coming, horizon: 600) == nil }())
check("too low: no alert", w.pass(of: jumbo(coming.location, track: 90, altitude: 1_500), horizon: 600) == nil)
check("too high: no alert", w.pass(of: jumbo(Geo.destination(gru, heading: 0, meters: 1_000), track: nil, altitude: 9_000), horizon: 600) == nil)
check("too far: no alert", { var s = w; s.rangeKm = 5; return s.pass(of: coming, horizon: 600) == nil }())
check("no track, in view: now", w.pass(of: jumbo(base, track: nil), horizon: 600)?.entersIn == 0)
check("no location marked: nothing to calculate", SkyWindow().pass(of: coming, horizon: 600) == nil)

// Altitude limit. The test aircraft flies at 5,800 m, about 19,029 ft.
func allowed(below feet: Double?, climbing rate: Double = 0) -> Bool? {
    var a = coming; a.verticalRate = rate
    var s = Settings(); s.maxAltitudeFeet = feet
    return w.pass(of: a, horizon: 600).map(s.allows)
}
check("below the limit: alert", allowed(below: 20_000) == true)
check("above the limit: no alert", allowed(below: 19_000) == false)
check("no limit: any altitude", allowed(below: nil) == true)
check("descending: the altitude on entry counts", allowed(below: 15_000, climbing: -10) == true)
check("climbing: the altitude on entry counts", allowed(below: 20_000, climbing: 5) == false)

// Climb after takeoff
func risen(_ seconds: Double, rate: Double, speed: Double = 130, altitude: Double = 1_500) -> Double? {
    var a = coming; a.verticalRate = rate; a.speed = speed; a.altitude = altitude
    var t = Trajectory(a); return t.map { _ in t!.at(seconds).altitude - altitude }
}
check("a slow start gets close to the typical climb", risen(300, rate: 4).map { near($0, 2_266, 5) } ?? false, risen(300, rate: 4) as Any)
check("a fast start does too", risen(300, rate: 16).map { near($0, 3_307, 5) } ?? false, risen(300, rate: 16) as Any)
check("the next seconds follow the current rate", risen(10, rate: 4).map { near($0, 43, 2) } ?? false, risen(10, rate: 4) as Any)
check("level, descending, slow or already high: no typical climb", risen(300, rate: 0) == 0 && risen(100, rate: -5) == -500 && risen(300, rate: 4, speed: 60) == 720 && risen(300, rate: 4, altitude: 6_000) == 720)

// Network responses
let json = #"{"ac":[{"hex":"a1","t":"A388","flight":"UAE261  ","lat":-23,"lon":-46,"alt_baro":35000,"gs":480,"track":10,"seen_pos":3},{"hex":"a2","t":"B748","lat":-23,"lon":-46,"alt_baro":"ground"},{"hex":"a3","lat":-23,"lon":-46,"alt_baro":100,"seen_pos":500}]}"#
let parsed = Flights.parse(Data(json.utf8)) ?? []
check("reads the A380, drops ground and old positions", parsed.map(\.id) == ["a1"], parsed)
check("converts feet and knots", parsed.first.map { near($0.altitude, 10_668, 1) && near($0.speed!, 246.9, 0.1) } ?? false)
check("recognizes models", parsed[0].isA380 && !parsed[0].is747)
var untyped = parsed[0]; untyped.type = ""; untyped.age = 1
check("merges sources without losing the model", Flights.merge([parsed, [untyped]]).map { [$0.type, "\($0.age)"] } == [["A388", "1.0"]])
check("rounds the point it sends", Flights.roundedCenter(Coordinate(lat: -23.5871, lon: -46.6823)) == Coordinate(lat: -23.5, lon: -46.5))

// Turn to the selected heading
var straight = coming; straight.turningTo = 90
check("no turn left: straight line", w.pass(of: straight, horizon: 600) == p)
var leaving = coming; leaving.turningTo = 270
check("about to turn back: no alert", w.pass(of: leaving, horizon: 600) == nil)
// Flies north, far from the view, and turns east: only the turn brings it to the window.
var turning = jumbo(Geo.destination(Geo.destination(gru, heading: 270, meters: 25_000), heading: 0, meters: 3_000), track: 0)
check("in a straight line it would not pass", w.pass(of: turning, horizon: 60) == nil)
turning.turningTo = 90
check("the turn brings it into view", w.pass(of: turning, horizon: 90) != nil)
var trajectory = Trajectory(turning)!
let afterTurn = trajectory.at(120).location, oneMore = trajectory.at(121).location
check("ends on the selected heading", near(Geo.azimuth(from: afterTurn, to: oneMore), 90, 0.5))
check("moves at the right speed", near(Geo.distance(afterTurn, oneMore), 250, 1))
func reading(_ track: Double, selected: Double?, age: Double = 0) -> Aircraft { var a = jumbo(gru, track: track, age: age); a.selectedHeading = selected; return a }
func target(_ before: Aircraft, _ now: Aircraft, _ s: Double = 10) -> Double? { Turn.mark([now], before: [before], elapsed: s)[0].turningTo }
check("turning to the setting: turn", target(reading(0, selected: 90), reading(10, selected: 90)) == 90)
check("turning through north", target(reading(5, selected: 300), reading(355, selected: 300)) == 300)
check("setting just changed: turn", target(reading(0, selected: 0), reading(0, selected: 90)) == 90)
check("flying straight with an old setting: ignore", target(reading(0, selected: 90), reading(0, selected: 90)) == nil)
check("turning the other way: ignore", target(reading(0, selected: 90), reading(350, selected: 90)) == nil)
check("already on the heading: ignore", target(reading(70, selected: 90), reading(88, selected: 90)) == nil)
check("reading too old: ignore", target(reading(0, selected: 90), reading(10, selected: 90), 60) == nil)
var inTurn = reading(10, selected: 90, age: 2); inTurn.turningTo = 90
check("the same position read again keeps the turn", target(inTurn, reading(10, selected: 90, age: 12)) == 90)
func navigation(_ modes: String, _ lat: Double, _ lon: Double) -> Double? {
    Flights.parse(Data(#"{"aircraft":[{"hex":"a1","lat":\#(lat),"lon":\#(lon),"alt_baro":9000,"nav_heading":100,"nav_modes":[\#(modes)]}]}"#.utf8))?.first?.selectedHeading
}
check("magnetic becomes true north in São Paulo", navigation(#""autopilot""#, -23.5, -46.5).map { near($0, 78.1, 0.5) } ?? false)
check("magnetic becomes true north in Sydney", navigation(#""autopilot""#, -33.9, 151.2).map { near($0, 112.8, 0.5) } ?? false)
check("following the programmed route: ignore", navigation(#""autopilot","lnav""#, -23.5, -46.5) == nil)

// Routes: three aircraft came from the west and turned north at the same place; a fourth one went straight.
for center in [Coordinate(lat: -23.55, lon: -46.63), Coordinate(lat: 51.5, lon: -0.1)] {
    let place = "routes around \(center.lat): ", kmPerLon = 111.195 * cos(Geo.radians(center.lat))
    var raw: [Int16] = []
    func add(_ offset: Int16, turns: Bool) {
        for i in 0..<40 {
            let k = Int16(i), ahead = min(k, 20) * 250 - 5_000 // 2.5 km every 10 s
            raw += turns ? [ahead, offset + max(0, k - 20) * 250, 3_000 - k * 20] : [k * 250 - 5_000, offset, 3_000]
        }
        raw += [.min, .min, .min]
    }
    add(0, turns: true); add(20, turns: true); add(-20, turns: true); add(5, turns: false)
    let routes = Routes(raw.withUnsafeBytes { Data($0) }, center: center)
    func at(_ kmEast: Double, _ kmNorth: Double = 0, track: Double = 90) -> Aircraft {
        jumbo(Coordinate(lat: center.lat + kmNorth / 111.195, lon: center.lon + kmEast / kmPerLon), track: track, altitude: 2_900)
    }
    let west = at(-10) // 40 s before the turn
    let route = routes.predict(west)
    check(place + "follows the majority in the turn", route.map { near($0[10].location.lat, center.lat + 15 / 111.195, 0.01) && near($0[10].location.lon, center.lon, 0.01) } ?? false, route?[10] as Any)
    check(place + "starts at the aircraft", route?[0].location == west.location && route?[0].altitude == 2_900)
    check(place + "descends with the route", route.map { near($0[10].altitude, 2_700, 5) } ?? false, route?[10] as Any)
    check(place + "opposite track has no route", routes.predict(at(-10, track: 270)) == nil)
    check(place + "outside the area has no route", routes.predict(at(350, 70)) == nil)
    check(place + "fewer than three aircraft is not a route", routes.predict(at(15)) == nil)
    var routed = west; routed.route = route
    var t = Trajectory(routed)!
    check(place + "goes straight after the route", { let a = t.at(300), b = t.at(310); return near(Geo.distance(a.location, b.location), 2_500, 30) && near(Geo.difference(Geo.azimuth(from: a.location, to: b.location), 0), 0, 1) }())
    check(place + "a known turn wins over the route", { var a = west; a.turningTo = 0; return routes.apply([a, west]).map { $0.route != nil } == [false, true] }())
}

// The view from the window
func over(_ track: Double?, age: Double = 0, altitude: Double = 5_800) -> Aircraft { jumbo(base, track: track, altitude: altitude, age: age) }
func look(_ a: Aircraft, _ w: SkyWindow = w) -> String { Phrases.whereToLook(w.sightings(of: a, at: [0])[0], w) }
check("in the middle of the window", look(over(90)) == "Right in the middle, 30° above the horizon", look(over(90)))
check("the age of the position moves the aircraft", look(over(90, age: 10)).hasPrefix("A little to the right") && look(over(270, age: 30)).hasPrefix("At the left edge"), look(over(90, age: 10)))
check("no track: stays at the last position", look(over(nil, age: 30)).hasPrefix("Right in the middle") && Phrases.movement(over(nil), w) == "Last position received.")
check("the side follows the width of the view", { var s = w; s.width = 30; return look(over(90, age: 10), s) }().hasPrefix("At the right edge"))
check("the height does not depend on where the sky starts", { var s = w; s.minElevation = 0; return look(over(90), s) }() == "Right in the middle, 30° above the horizon")
let low = over(90, altitude: 1_500), lowSighting = w.sighting(low)!
check("in the shaded area but behind the buildings", w.inSector(lowSighting) && !w.sees(lowSighting) && look(low) == "Right in the middle, behind the buildings", look(low))
check("says it is not going to appear", Phrases.movement(low, w).hasSuffix("Not expected in your view in the next 5 min."), Phrases.movement(low, w))
check("says the side and when it leaves", Phrases.movement(over(90, age: 10), w) == "Moving right. Leaves in 30 s.", Phrases.movement(over(90, age: 10), w))
check("head-on: getting closer", Phrases.movement(jumbo(Geo.destination(gru, heading: 0, meters: 20_000), track: 180), w).hasPrefix("Getting closer."))
check("outside the area: says when it appears", Phrases.movement(coming, w) == "Outside the area shaded on the map. Appears in 3 min.", Phrases.movement(coming, w))
check("the view follows a known turn", { var a = over(90); a.turningTo = 0; return w.sightings(of: a, at: [0, 30])[1].azimuth < w.sightings(of: over(90), at: [0, 30])[1].azimuth - 5 }())
check("no location marked: nothing to look at", SkyWindow().sightings(of: coming, at: [0]).isEmpty)
func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
check("sun overhead at the summer solstice", Daylight.sunElevation(at: gru, date("2026-12-21T15:04:00Z")) > 88.5)
check("midday sun in winter", near(Daylight.sunElevation(at: gru, date("2026-06-21T15:08:00Z")), 43.1, 0.5))
check("day, twilight and night", ["2026-12-21T18:00:00Z", "2026-12-21T21:50:00Z", "2026-12-22T01:00:00Z"].map { Daylight(at: gru, date($0)) } == [.day, .twilight, .night])

// Flight card
let routeJson = #"{"_airports":[{"iata":"DXB","icao":"OMDB","location":"Dubai"},{"iata":"","icao":"SBGR","location":"S\u00e3o Paulo"}]}"#
check("reads the route", FlightRoute.parse(Data(routeJson.utf8)).map { Phrases.route(.found($0)) } == "Dubai (DXB) → São Paulo (SBGR)", FlightRoute.parse(Data(routeJson.utf8)) as Any)
check("an incomplete route does not count", FlightRoute.parse(Data("{}".utf8)) == nil && FlightRoute.parse(Data(#"{"_airports":[{"iata":"DXB"}]}"#.utf8)) == nil)
check("address of the route", FlightRoute.url("UAE261")?.path == "/routes/UA/UAE261.json")
check("only airline callsigns are looked up", ["", "PTBXY", "N883LD", "../x", "UAE2/1"].allSatisfy { FlightRoute.url($0) == nil })
func climbing(_ feetPerMinute: Double) -> String { var a = coming; a.verticalRate = feetPerMinute * 0.3048 / 60; return Phrases.altitude(a) }
check("altitude says if it climbs or descends", [climbing(0), climbing(1_000), climbing(-1_500)] == ["19,000 ft", "19,000 ft, climbing 1,000 ft/min", "19,000 ft, descending 1,500 ft/min"], climbing(-1_500))
check("a small change is level flight", climbing(150) == "19,000 ft")
check("speed in km/h and knots", Phrases.speed(250) == "900 km/h (486 kt)", Phrases.speed(250))

// Regions
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let regions = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter(\.hasDirectoryPath).map { ($0.lastPathComponent, Region.load($0)) }
check("every region opens and has routes", !regions.isEmpty && regions.allSatisfy { ($0.1?.routes()?.points ?? 0) > 1_000 && ($0.1?.days ?? 0) > 0 }, regions.map(\.0))
let all = regions.compactMap(\.1)
check("São Paulo uses its own region", Region.around(cgh, in: all)?.name == "São Paulo")
check("London has no region yet", Region.around(Coordinate(lat: 51.5, lon: -0.1), in: all) == nil)
if let sp = all.first(where: { $0.name == "São Paulo" }) {
    check("models add up their versions", Catalog.model("A320").map(sp.flights) == 1116)
    check("airlines add up their codes", (sp.traffic()["LATAM"]?.flights ?? 0) > 1_900)
}

// Names
func named(_ type: String, _ callsign: String, _ description: String = "") -> String { var a = coming; a.type = type; a.callsign = callsign; a.description = description; return Phrases.name(a) }
check("commercial name", [named("B738", "RYR1642"), named("B38M", "GLO1"), named("A20N", "LAN762"), named("E295", "AZU5031"), named("A388", "UAE261"), named("B742", "XYZ1")]
    == ["Ryanair 737-800", "Gol 737 MAX 8", "LATAM A320neo", "Azul Embraer E195-E2", "Emirates A380", "747 XYZ1"])
check("not in the table: uses the description", named("R44", "PRABC", "ROBINSON R-44 Raven") == "Robinson R-44 Raven PRABC")
check("manufacturer with two words", named("EC30", "PRABC", "AIRBUS HELICOPTERS EC-130") == "Airbus Helicopters EC-130 PRABC")
check("no description: the code stays", named("ZZZZ", "PRABC") == "ZZZZ PRABC" && named("", "PRABC") == "Aircraft PRABC")

// Choice of models and airlines
func flying(_ type: String, _ callsign: String) -> Aircraft { var a = coming; a.type = type; a.callsign = callsign; return a }
func wants(_ models: Set<String>, _ airlines: Set<String>, _ type: String, _ callsign: String) -> Bool {
    var s = Settings(); s.models = models; s.airlines = airlines
    return s.wants(flying(type, callsign))
}
check("out of the box: 747 and A380", ["B748", "B744", "BLCF", "A388"].allSatisfy { Settings().wants(flying($0, "XYZ1")) } && !Settings().wants(flying("B77W", "UAE1")))
check("a model covers all its versions", wants(["777"], [], "B77W", "SWR92") && wants(["777"], [], "B77L", "ETH506") && !wants(["777"], [], "B789", "SWR92"))
check("an airline covers any model", wants([], ["Emirates"], "B77L", "UAE9CM") && wants([], ["Emirates"], "", "UAE261") && !wants([], ["Emirates"], "A388", "QFA1"))
check("an airline covers all its codes", ["TAM3456", "LAN750", "LAP1301", "ARE4000"].allSatisfy { wants([], ["LATAM"], "A320", $0) } && wants([], ["easyJet"], "A320", "EJU12"))
check("one of the two is enough", wants(["747"], ["Gol"], "B738", "GLO1642") && wants(["747"], ["Gol"], "B748", "DLH506"))
check("nothing checked: no alert", !wants([], [], "A388", "UAE261") && !wants([], [], "", ""))
check("every aircraft ignores the choice", { var s = Settings(); s.models = []; s.alertAll = true; return s.wants(flying("", "")) }())
check("a registration is not an airline", Airlines.name("PTBXY") == nil && Airlines.name("PTB2204") == "Voepass" && Airlines.name("TAM") == nil)
check("ids and codes do not repeat", Set(Catalog.models.map(\.id)).count == Catalog.models.count
    && Set(Catalog.models.flatMap(\.codes)).count == Catalog.models.flatMap(\.codes).count)
check("frequency in words", [0, 1, 2, 4, 13, 148, 1116].map { Phrases.frequency($0, days: 3) }
    == ["none in 3 days", "once in 3 days", "2 times in 3 days", "about 1 a day", "about 4 a day", "about 50 a day", "about 370 a day"], [0, 1, 2, 4, 13, 148, 1116].map { Phrases.frequency($0, days: 3) })

// Whoever already uses the app cannot lose the window or the choice.
func legacy(_ choice: String) -> Settings? {
    Settings(legacy: Data(#"{"janela":{"ponto":{"lat":-23.5,"lon":-46.6},"direcao":60,"abertura":67,"elevacaoMinima":18,"elevacaoMaxima":70,"altitude":601,"alcanceKm":25},\#(choice),"avisarTodos":false,"antecedenciaMin":1}"#.utf8))
}
let oldWindow = SkyWindow(location: Coordinate(lat: -23.5, lon: -46.6), heading: 60, width: 67, minElevation: 18, maxElevation: 70, altitude: 601, rangeKm: 25)
check("reads the settings of the first version", legacy(#""avisar747":true,"avisarA380":false"#) == Settings(window: oldWindow, models: ["747"], airlines: [], alertAll: false, minutesBefore: 1))
check("747 and A380 turned off stay off", legacy(#""avisar747":false,"avisarA380":false"#)?.models == [])
check("reads the settings of the second version", legacy(#""modelos":["787"],"companhias":["Gol"]"#) == Settings(window: oldWindow, models: ["787"], airlines: ["Gol"], alertAll: false, minutesBefore: 1))
var chosen = Settings(); chosen.models = ["787"]; chosen.airlines = ["TAP", "Gol"]; chosen.window = oldWindow
check("saves and reads the choice", (try? JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(chosen))) == chosen)
check("settings saved without an altitude limit still open", {
    guard let d = try? JSONEncoder().encode(chosen), !String(decoding: d, as: UTF8.self).contains("maxAltitudeFeet") else { return false }
    return (try? JSONDecoder().decode(Settings.self, from: d)) == chosen
}())
check("saves and reads the altitude limit", { var s = chosen; s.maxAltitudeFeet = 8_000; return (try? JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(s))) == s }())

// When to alert
let t0 = Date(timeIntervalSince1970: 0)
func forecast(_ entersIn: Double) -> [Forecast] {
    var q = p!; q.entersIn = entersIn
    return [Forecast(aircraft: coming, pass: q)]
}
func alerts(_ readings: [[Forecast]]) -> [Int] {
    var g = Watcher(confirmations: 2)
    return readings.enumerated().map { g.evaluate($1, at: t0 + Double($0) * 10).count }
}
check("alerts on the second reading in a row", alerts([forecast(200), forecast(190), forecast(180)]) == [0, 1, 0])
check("a forecast that vanishes starts over", alerts([forecast(200), [], forecast(180), forecast(170)]) == [0, 0, 0, 1])
check("in view: alerts right away", alerts([forecast(0), forecast(0)]) == [1, 0])
check("early and then in view: two alerts", alerts([forecast(30), forecast(20), forecast(0), forecast(0)]) == [0, 1, 1, 0])
check("no early alert after the pass", alerts([forecast(0), forecast(90), forecast(80)]) == [1, 0, 0])
func rising(to top: Double) -> String {
    func at(_ azimuth: Double) -> Sighting { Sighting(azimuth: w.heading + azimuth, elevation: 16, distanceKm: 12) }
    return Phrases.detail(coming, Pass(entersIn: 60, duration: 120, ongoing: false, atEntry: at(-40), atExit: at(40), entryAltitude: 3_000, closestKm: 7, highestElevation: top), w)
}
check("the alert says how high it gets", rising(to: 25) == "Appears on the left, 16° above the horizon, rises to 25°, and leaves on the right. Visible for 2 min. Closest point: 7 km.", rising(to: 25))
check("a small rise is left out", rising(to: 18).hasPrefix("Appears on the left, 16° above the horizon, and leaves on the right."), rising(to: 18))
print("Example:", Phrases.title(coming, p!), "|", Phrases.detail(coming, p!, w))
print(failures == 0 ? "\nAll good" : "\n\(failures) failure(s)")
exit(failures == 0 ? 0 : 1)
