"""Fetches the original weights of Qwen3.5 0.8B (Apache 2.0) for training into ./base, from the published package ai/qwen3.5, and checks them."""
import urllib.request as u,json,os,subprocess,hashlib
repo="ai/qwen3.5"; os.makedirs("base",exist_ok=True)
t=json.load(u.urlopen(f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{repo}:pull"))["token"]
m=json.load(u.urlopen(u.Request(f"https://registry-1.docker.io/v2/{repo}/manifests/0.8b-safetensors",headers={"Authorization":"Bearer "+t,"Accept":"application/vnd.oci.image.manifest.v1+json"})))
for l in m["layers"]:
    n=os.path.basename(l["annotations"]["org.cncf.model.filepath"]); p="base/"+n
    if os.path.exists(p) and os.path.getsize(p)==l["size"]: pass
    else: subprocess.run(["curl","-fsSL","--retry","3","-H","Authorization: Bearer "+t,"-o",p,f"https://registry-1.docker.io/v2/{repo}/blobs/{l['digest']}"],check=True)
    h=hashlib.sha256(open(p,"rb").read()).hexdigest(); print(n,l["size"],"ok" if "sha256:"+h==l["digest"] else "BAD")
