# Transforma o histórico já filtrado (um .jsonl.gz por dia) no arquivo de rotas do app.
# Uso: python3 gera-rotas.py <saida.bin> <dia1.jsonl.gz> [...]. Guarda só posição e altitude, sem voo nem matrícula.
import sys, json, gzip, math, struct
LAT, LON = -23.55, -46.63
KX, KY, PASSO, LADO, TETO = 111.195 * math.cos(math.radians(LAT)), 111.195, 10, 120, 9000
saida, n, trajetos = bytearray(), 0, 0
def grava(l):
    global n, trajetos
    if len(l) < 8: return
    for q in l: saida.extend(struct.pack('<3h', *q))
    saida.extend(struct.pack('<3h', -32768, -32768, -32768)); n += len(l); trajetos += 1
for arq in sys.argv[2:]:
    for linha in gzip.open(arq, 'rt'):
        dif = 300.0  # quanto a altitude geométrica passa da barométrica, atualizado a cada ponto que traz as duas
        pts = []
        for p in json.loads(linha)['p']:
            if not isinstance(p[3], (int, float)) or not p[4] or p[4] < 80: continue
            if p[9] is not None: dif = p[9] - p[3]
            if not pts or p[0] > pts[-1][0]: pts.append((p[0], (p[2] - LON) * KX, (p[1] - LAT) * KY, (p[3] + dif) * .3048))
        atual, i = [], 0
        t = pts[0][0] if pts else 0
        while pts and i + 1 < len(pts):
            a, b = pts[i], pts[i + 1]
            if t > b[0]: i += 1; continue
            if b[0] - a[0] > 40: grava(atual); atual = []; i += 1; t = b[0]; continue
            f = (t - a[0]) / (b[0] - a[0]); x, y, z = (a[k] + f * (b[k] - a[k]) for k in (1, 2, 3))
            if abs(x) < LADO and abs(y) < LADO and 0 < z < TETO: atual.append((round(x * 100), round(y * 100), round(z)))
            else: grava(atual); atual = []
            t += PASSO
        grava(atual)
open(sys.argv[1], 'wb').write(saida)
print(f'{trajetos} trajetos, {n} pontos, {len(saida) / 1e6:.1f} MB')
