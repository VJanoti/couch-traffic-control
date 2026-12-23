# Conta, no histórico já filtrado, os voos de cada modelo e companhia que passaram a até 30 km do centro de São Paulo.
# Uso: python3 gera-frequencia.py <Fontes/Frequencia.swift> <dia1.jsonl.gz> [...]
import sys, json, gzip, math, re, collections
LAT, LON, RAIO = -23.55, -46.63, 30
KX, KY = 111.195 * math.cos(math.radians(LAT)), 111.195
linhas = [(arq, json.loads(l)) for arq in sys.argv[2:] for l in gzip.open(arq, 'rt')]
# Às vezes o modelo falta num dia e aparece em outro.
tipos = {j['hex']: j['t'] for _, j in linhas if j.get('t')}
voos = {(arq, j['hex'], p[7]) for arq, j in linhas for p in j['p'] if math.hypot((p[1] - LAT) * KY, (p[2] - LON) * KX) <= RAIO}
# Antes de o avião transmitir o número do voo, o trecho vem em branco.
com_numero = {(a, h) for a, h, v in voos if v}
modelos, companhias = collections.Counter(), collections.defaultdict(collections.Counter)
for arq, hexa, voo in voos:
    if not voo and (arq, hexa) in com_numero: continue
    t = tipos.get(hexa, '')
    modelos[t] += 1
    if re.match(r'[A-Z]{3}\d', voo): companhias[voo[:3]][t] += 1
def lista(c): return '[' + ', '.join(f'"{k}": {n}' for k, n in sorted(c.items(), key=lambda x: (-x[1], x[0]))) + ']'
with open(sys.argv[1], 'w') as f:
    f.write(f'''/// Gerado por Ferramentas/gera-frequencia.py a partir do histórico do adsb.lol (ODbL, ver Dados/LICENCA.md).
/// Voos que passaram a até {RAIO} km do centro de São Paulo de 19 a 21/12/2026. Código vazio: a rede não informou o modelo.
enum Frequencia {{
    static let dias = {len(sys.argv) - 2}

    static let modelos: [String: Int] = {lista(modelos)}

    static let companhias: [String: [String: Int]] = [
''')
    for c, m in sorted(companhias.items(), key=lambda x: (-sum(x[1].values()), x[0])): f.write(f'        "{c}": {lista(m)},\n')
    f.write('    ]\n}\n')
print(sum(modelos.values()), 'voos,', modelos[''], 'sem modelo,', len(companhias), 'siglas')
