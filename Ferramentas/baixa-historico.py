# Lê o histórico de um dia do adsb.lol direto da rede e guarda só os trechos em volta de São Paulo.
# Uso: python3 baixa-historico.py 2026.12.19 <saida.jsonl.gz>
import sys,io,json,gzip,tarfile,time,urllib.request
dia,saida=sys.argv[1],sys.argv[2]; tag=f'v{dia}-planes-readsb-prod-0'
base=f'https://github.com/adsblol/globe_history_{dia[:4]}/releases/download/{tag}/{tag}.tar.'
class Rede(io.RawIOBase):
    def __init__(s): s.partes=['aa','ab']; s.pos=0; s.r=None; s.tam=None; s.total=0
    def readable(s): return True
    def abre(s):
        q=urllib.request.Request(base+s.partes[0],headers={'User-Agent':'janela-do-ceu/1.0','Range':f'bytes={s.pos}-'})
        s.r=urllib.request.urlopen(q,timeout=30); s.tam=int(s.r.headers['Content-Range'].split('/')[1])
    def readinto(s,b):
        falhas=0
        while s.partes:
            try:
                if s.r is None: s.abre()
                d=s.r.read(len(b))
            except Exception as e:
                falhas+=1; s.r=None
                if falhas>8: raise
                time.sleep(2*falhas); continue
            if d: b[:len(d)]=d; s.pos+=len(d); s.total+=len(d); return len(d)
            s.r=None
            if s.pos>=s.tam: s.partes.pop(0); s.pos=0
        return 0
rede=Rede(); t0=time.time(); n=g=0
with gzip.open(saida+'.tmp','wt') as out, tarfile.open(fileobj=io.BufferedReader(rede,1<<20),mode='r|') as tar:
    for m in tar:
        if not m.isfile() or 'trace_full_' not in m.name: continue
        n+=1; d=tar.extractfile(m).read()
        if d[:2]==b'\x1f\x8b': d=gzip.decompress(d)
        if n%2000==0: print(f'{n} avioes, {g} em SP, {rede.total/1e9:.2f} GB, {time.time()-t0:.0f} s',flush=True)
        if not (b',-23.' in d or b',-24.' in d or b',-22.' in d): continue
        try: j=json.loads(d)
        except ValueError: continue
        p=[];voo=''
        for x in j.get('trace',[]):
            if len(x)>8 and x[8] and x[8].get('flight'): voo=x[8]['flight'].strip()
            if -24.6<x[1]<-22.5 and -47.9<x[2]<-45.4 and x[3]!='ground' and x[3] is not None:
                det=x[8] or {} if len(x)>8 else {}
                p.append([round(j['timestamp']+x[0],1),x[1],x[2],x[3],x[4],x[5],x[7],voo,det.get('nav_heading'),x[10] if len(x)>10 else None])
        if len(p)>3: g+=1; out.write(json.dumps({'hex':j['icao'],'r':j.get('r'),'t':j.get('t'),'p':p},separators=(',',':'))+'\n')
import os; os.rename(saida+'.tmp',saida); print(f'FIM {n} avioes, {g} em SP, {rede.total/1e9:.2f} GB, {time.time()-t0:.0f} s')
