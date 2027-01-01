import pyreadr,json,re,unicodedata,sys
d=pyreadr.read_r(sys.argv[1]); d=list(d.values())[0]
g=json.load(open('/home/user/news/game/data/countries.json'))['countries']
print(d.shape, d.year.min(), d.year.max(), d.country_text_id.nunique())
N=lambda s: re.sub(r'[^a-z0-9]','',unicodedata.normalize('NFKD',str(s)).encode('ascii','ignore').decode().lower())
W=lambda s: {w for w in re.findall(r'[a-z]+',unicodedata.normalize('NFKD',str(s)).encode('ascii','ignore').decode().lower()) if w not in('party','the','of','and','for')}
have=seat=tot=cg=full=0; out={}
for c,x in g.items():
    ps=[p for p in x.get('parliament',{}).get('parties',[]) if p[0]!='Others']
    if not ps: continue
    v=d[(d.country_text_id==c)&(d.v2pariglef.notna())].sort_values('year').drop_duplicates('v2paid',keep='last')
    s=sum(p[2] for p in ps); m=0
    for p in ps:
        best=None
        for r in v.itertuples():
            a=(p[1] and N(p[1])==N(r.v2pashname)) or N(p[0])==N(r.v2paenname)
            w1,w2=W(p[0]),W(r.v2paenname); a=a or (w1 and w2 and len(w1&w2)/len(w1|w2)>=0.6)
            if a and (best is None or r.year>best.year): best=r
        if best is not None: m+=p[2]; out.setdefault(c,[]).append((p[0],round(best.v2pariglef,2),int(best.year)))
    tot+=1; seat+=m/s; full+=m/s>=0.66; have+=m>0
print('countries with parties',tot,'any match',have,'two thirds of seats matched',full,'mean seat share matched',round(seat/tot,2))
print(out.get('DEU'),out.get('IND'),out.get('NGA'),sep='\n')
cols=[c for c in d.columns if re.match(r'v2pa[a-z]+$',c)]; print(cols)
