# Reads one day of the adsb.lol history straight from the network and keeps only the stretches around a point.
# Usage: python3 fetch_history.py <latitude> <longitude> 2026.12.19 <folder>. Downloads about 3.5 GB and saves <folder>/2026.12.19.jsonl.gz.
import sys, io, os, json, gzip, math, tarfile, time, urllib.request, urllib.error

SIDE = 125  # km from the center to each edge of the area

def difference(a, b): return (a - b + 180) % 360 - 180

def area(lat, lon):
    """Says whether a point is in the area, and gives a quick text filter that is true for every file that may have one."""
    dlat, dlon = SIDE / 111.195, SIDE / 111.195 / math.cos(math.radians(lat))
    steps = [lat - dlat + i * 0.01 for i in range(int(2 * dlat / 0.01) + 2)]
    marks = {f',{"-" if x < 0 else ""}{int(abs(x))}.'.encode() for x in steps}
    return (lambda y, x: abs(y - lat) < dlat and abs(difference(x, lon)) < dlon), (lambda raw: any(m in raw for m in marks))

class Release(io.RawIOBase):
    """The parts of a day (.aa, .ab, ...) as a single file, resuming when the connection drops."""
    def __init__(self, day):
        tag = f'v{day}-planes-readsb-prod-0'
        self.base = f'https://github.com/adsblol/globe_history_{day[:4]}/releases/download/{tag}/{tag}.tar.a'
        self.part, self.pos, self.size, self.response, self.total = 0, 0, None, None, 0
    def readable(self): return True
    def connect(self):
        request = urllib.request.Request(self.base + chr(ord('a') + self.part), headers={'User-Agent': 'couch-traffic-control/1.0', 'Range': f'bytes={self.pos}-'})
        self.response = urllib.request.urlopen(request, timeout=30)
        self.size = int(self.response.headers['Content-Range'].split('/')[1])
    def readinto(self, buffer):
        failures = 0
        while True:
            try:
                if self.response is None: self.connect()
                data = self.response.read(len(buffer))
            except Exception as e:
                if isinstance(e, urllib.error.HTTPError) and e.code == 404 and self.part > 0 and self.pos == 0: return 0  # no more parts
                failures += 1; self.response = None
                if failures > 8: raise
                time.sleep(2 * failures); continue
            if data:
                buffer[:len(data)] = data; self.pos += len(data); self.total += len(data)
                return len(data)
            self.response = None
            if self.pos >= self.size: self.part += 1; self.pos = 0

def stretch(trace, inside):
    points, flight = [], ''
    for x in trace.get('trace', []):
        details = (x[8] if len(x) > 8 else None) or {}
        if details.get('flight'): flight = details['flight'].strip()
        if x[3] is not None and x[3] != 'ground' and inside(x[1], x[2]):
            points.append([round(trace['timestamp'] + x[0], 1), x[1], x[2], x[3], x[4], x[5], x[7], flight, details.get('nav_heading'), x[10] if len(x) > 10 else None])
    return points

def main():
    lat, lon, day, folder = float(sys.argv[1]), float(sys.argv[2]), sys.argv[3], sys.argv[4]
    inside, maybe = area(lat, lon)
    release, start, seen, kept = Release(day), time.time(), 0, 0
    output = os.path.join(folder, day + '.jsonl.gz')
    def status(): return f'{seen} aircraft, {kept} in the area, {release.total / 1e9:.2f} GB, {time.time() - start:.0f} s'
    with gzip.open(output + '.tmp', 'wt') as out, tarfile.open(fileobj=io.BufferedReader(release, 1 << 20), mode='r|') as tar:
        for member in tar:
            if not member.isfile() or 'trace_full_' not in member.name: continue
            seen += 1
            raw = tar.extractfile(member).read()
            if raw[:2] == b'\x1f\x8b': raw = gzip.decompress(raw)
            if seen % 2000 == 0: print(status(), flush=True)
            if not maybe(raw): continue
            try: trace = json.loads(raw)
            except ValueError: continue
            points = stretch(trace, inside)
            if len(points) > 3:
                kept += 1
                out.write(json.dumps({'hex': trace['icao'], 'r': trace.get('r'), 't': trace.get('t'), 'p': points}, separators=(',', ':')) + '\n')
    os.rename(output + '.tmp', output)
    print('DONE', status())

if __name__ == '__main__': main()
