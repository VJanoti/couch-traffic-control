# Turns the days saved by fetch_history.py into a region: the routes flown there and how often each model and airline shows up.
# Usage: python3 make_region.py "São Paulo" <latitude> <longitude> Regions/sao-paulo <day1.jsonl.gz> [...]
# Keeps only positions, altitudes and totals, without flight numbers or registrations.
import sys, os, re, json, gzip, math, struct, collections, datetime

STEP, SIDE, CEILING, RADIUS = 10, 120, 9000, 30  # seconds between points, km, meters, km for the flight count
name, lat, lon, folder, files = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4], sorted(sys.argv[5:])
KX, KY = 111.195 * math.cos(math.radians(lat)), 111.195

def east(x): return ((x - lon + 180) % 360 - 180) * KX
def north(y): return (y - lat) * KY

def paths(points):
    """Splits the track of an aircraft into paths with one point every STEP seconds."""
    offset, track = 300.0, []  # how far the geometric altitude is above the barometric one, updated whenever a point has both
    for p in points:
        if not isinstance(p[3], (int, float)) or not p[4] or p[4] < 80: continue
        if p[9] is not None: offset = p[9] - p[3]
        if not track or p[0] > track[-1][0]: track.append((p[0], east(p[2]), north(p[1]), (p[3] + offset) * .3048))
    current, i, t = [], 0, track[0][0] if track else 0
    while i + 1 < len(track):
        a, b = track[i], track[i + 1]
        if t > b[0]: i += 1; continue
        if b[0] - a[0] > 40: yield current; current = []; i += 1; t = b[0]; continue
        f = (t - a[0]) / (b[0] - a[0])
        x, y, z = (a[k] + f * (b[k] - a[k]) for k in (1, 2, 3))
        if abs(x) < SIDE and abs(y) < SIDE and 0 < z < CEILING: current.append((round(x * 100), round(y * 100), round(z)))
        else: yield current; current = []
        t += STEP
    yield current

days = [(f, json.loads(line)) for f in files for line in gzip.open(f, 'rt')]

routes, count = bytearray(), 0
for _, a in days:
    for path in paths(a['p']):
        if len(path) < 8: continue
        for point in path: routes.extend(struct.pack('<3h', *point))
        routes.extend(struct.pack('<3h', -32768, -32768, -32768)); count += 1

# Sometimes the type is missing on one day and shows up on another.
types = {a['hex']: a['t'] for _, a in days if a.get('t')}
flights = {(f, a['hex'], p[7]) for f, a in days for p in a['p'] if math.hypot(north(p[1]), east(p[2])) <= RADIUS}
# Before the aircraft sends its flight number, the stretch comes blank.
numbered = {(f, h) for f, h, flight in flights if flight}
models, airlines = collections.Counter(), collections.defaultdict(collections.Counter)
for f, h, flight in flights:
    if not flight and (f, h) in numbered: continue
    t = types.get(h, '')
    models[t] += 1
    if re.match(r'[A-Z]{3}\d', flight): airlines[flight[:3]][t] += 1

def ranked(c): return dict(sorted(c.items(), key=lambda x: (-x[1], x[0])))
dates = [datetime.datetime.strptime(os.path.basename(f)[:10], '%Y.%m.%d') for f in files]
first, last = min(dates), max(dates)
period = f'{first:%b} {first.day}'
if last > first: period += ' to ' + (f'{last.day}' if last.month == first.month else f'{last:%b} {last.day}')
period += f', {last.year}'
region = {'name': name, 'center': {'lat': lat, 'lon': lon}, 'period': period, 'days': len(files), 'radiusKm': RADIUS, 'models': ranked(models),
          'airlines': {k: ranked(v) for k, v in sorted(airlines.items(), key=lambda x: (-sum(x[1].values()), x[0]))}}

os.makedirs(folder, exist_ok=True)
open(os.path.join(folder, 'routes.bin'), 'wb').write(routes)
with open(os.path.join(folder, 'region.json'), 'w', encoding='utf-8') as out:
    json.dump(region, out, ensure_ascii=False, indent=1); out.write('\n')
print(f'{count} paths, {len(routes) / 1e6:.1f} MB; {sum(models.values())} flights, {models[""]} without a model, {len(airlines)} airline codes')
