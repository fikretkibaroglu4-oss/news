"""pull.py REPO TAG OUTDIR [all]: fetch gguf layers of a Docker Hub model package, verified by digest."""
import urllib.request as u,json,os,subprocess,hashlib,sys
repo,tag,out=sys.argv[1:4]; os.makedirs(out,exist_ok=True)
t=json.load(u.urlopen(f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{repo}:pull"))["token"]
A="application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json, application/vnd.oci.image.index.v1+json"
def man(ref): return json.load(u.urlopen(u.Request(f"https://registry-1.docker.io/v2/{repo}/manifests/{ref}",headers={"Authorization":"Bearer "+t,"Accept":A})))
m=man(tag)
if "manifests" in m: m=man(m["manifests"][0]["digest"])
for l in m["layers"]:
    n=os.path.basename((l.get("annotations") or {}).get("org.cncf.model.filepath","") or l["digest"][7:19])
    print(l["mediaType"],n,l["size"])
    if not n.endswith(".gguf") and "all" not in sys.argv: continue
    if "mmproj" in l["mediaType"]+n: continue
    p=out+"/"+n
    if not(os.path.exists(p) and os.path.getsize(p)==l["size"]): subprocess.run(["curl","-fsSL","--retry","3","-H","Authorization: Bearer "+t,"-o",p,f"https://registry-1.docker.io/v2/{repo}/blobs/{l['digest']}"],check=True)
    h=hashlib.sha256()
    with open(p,"rb") as f:
        while b:=f.read(1<<24): h.update(b)
    print(p,h.hexdigest(),"ok" if "sha256:"+h.hexdigest()==l["digest"] else "BAD")
