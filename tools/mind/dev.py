import json,sys,urllib.request as u,re,collections,time
port,data=sys.argv[1],sys.argv[2]; show=sys.argv[3:] 
rows=[json.loads(l) for l in open(data)]
def ask(s,t):
    b={"prompt":f"<|im_start|>system\n{s}<|im_end|>\n<|im_start|>user\n{t}<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n","n_predict":220,"temperature":0,"cache_prompt":True,"stop":["<|im_end|>"]}
    return json.load(u.urlopen(u.Request(f"http://127.0.0.1:{port}/completion",json.dumps(b).encode(),{"Content-Type":"application/json"})))["content"].strip()
def act(l):
    p=[x.strip() for x in l.split(" | ")]; return p[0],dict(x.split(": ",1) for x in p[1:] if ": " in x)
W=lambda t:{w.rstrip("s") for w in re.findall(r"[a-z0-9]+",t.lower())}-{"the","a","an","of","to","for","in","on","and","every","all","each"}
def near(a,b): a,b=W(a),W(b); return len(a&b)*2>=max(1,min(len(a),len(b))) if a or b else True
def score(task,g,w):
    if task in("terms",):
        G=[act(x) for x in g.split("\n")]; X=[act(x) for x in w.split("\n")]
        if len(G)!=len(X): return 0
        for (v,f),(v2,f2) in zip(sorted(G,key=lambda t:t[0]),sorted(X,key=lambda t:t[0])):
            if v!=v2 or any(not near(f.get(k,""),f2[k]) for k in f2 if k not in("ask","why")) or any(k not in f2 for k in f if k!="ask"): return 0
        return 1
    if task=="place": return int(g==w)
    if task=="judge": return int(g[:2]==w[:2])
    _,a=act("x | "+g);_,b=act("x | "+w); ks=[k for k in b if k!="why"]
    if task=="ideas": return None
    return sum(bool(W(a.get(k,""))&W(b[k])) or a.get(k)==b[k] for k in ks)/max(1,len(ks))
tot=collections.defaultdict(list); t0=time.time()
for r in rows:
    g=ask(r["s"],r["u"]); s=score(r["task"],g,r["a"]); tot[r["task"]].append(s or 0)
    if r["task"] in show and (s is None or s<1): print("##",r["u"].replace("\n"," / "),"\n  want:",r["a"].replace("\n"," // "),"\n  got: ",g.replace("\n"," // "),"\n")
for k,v in tot.items(): print(k,len(v),"%.2f"%(sum(v)/len(v)))
print("%.1f s each"%((time.time()-t0)/len(rows)))
