// Draws the app icon from the same Natural Earth outlines as the map: node tools/icon/build.js
// Writes game/icon.png (window, Linux), game/icon.ico (Windows) and game/icon.icns (macOS, with the margin and shadow of its icon grid).
const fs=require('fs'),path=require('path'),{chromium}=require('playwright');
const root=path.join(__dirname,'../..'),world=JSON.parse(fs.readFileSync(root+'/tools/cache/map/world.json')),LON=14,LAT=22,rad=Math.PI/180;
const P=([x,y])=>{const a=(x-LON)*rad,b=y*rad,c=LAT*rad,X=Math.cos(b)*Math.sin(a),Y=Math.cos(c)*Math.sin(b)-Math.sin(c)*Math.cos(b)*Math.cos(a),Z=Math.sin(c)*Math.sin(b)+Math.cos(c)*Math.cos(b)*Math.cos(a);return[X,Y,Z]};
const ring=r=>{let seen=false,d='',last=null;for(let i=0;i<r.length;i++){let[X,Y,Z]=P(r[i]);if(Z>0)seen=true;else{const n=Math.hypot(X,Y)||1;X/=n;Y/=n}const q=[X*100,-Y*100];if(last&&Math.hypot(q[0]-last[0],q[1]-last[1])<.35)continue;last=q;d+=(d?'L':'M')+q[0].toFixed(2)+' '+q[1].toFixed(2)}return seen&&d.includes('L')?d+'Z':''};
let land='';for(const f of world.features)if(f.geometry)for(const poly of f.geometry.type==='Polygon'?[f.geometry.coordinates]:f.geometry.coordinates)land+=ring(poly[0]);
const svg=(inset)=>{const s=1024,w=s-2*inset,r=w*.225,c=s/2,g=w*.40;return`<svg xmlns="http://www.w3.org/2000/svg" width="${s}" height="${s}" viewBox="0 0 ${s} ${s}"><defs>
<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f8cec"/><stop offset="1" stop-color="#0a46a8"/></linearGradient>
<linearGradient id="o" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fd0ff"/><stop offset="1" stop-color="#3b93ee"/></linearGradient>
<filter id="s" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="${w*.012}" stdDeviation="${w*.014}" flood-color="#000" flood-opacity=".28"/></filter><filter id="t" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="${w*.012}" stdDeviation="${w*.018}" flood-color="#04245c" flood-opacity=".45"/></filter></defs>
<rect x="${inset}" y="${inset}" width="${w}" height="${w}" rx="${r}" fill="url(#b)" ${inset?'filter="url(#s)"':''}/>
<circle cx="${c}" cy="${c}" r="${g}" fill="url(#o)" filter="url(#t)"/><g transform="translate(${c} ${c}) scale(${g/100})"><path d="${land}" fill="#fff" stroke="#fff" stroke-width=".4" stroke-linejoin="round"/></g></svg>`};
(async()=>{const b=await chromium.launch(),shot=async(inset,n)=>{const p=await b.newPage({viewport:{width:n,height:n}});await p.setContent(`<style>*{margin:0}svg{width:${n}px;height:${n}px;display:block}</style>${svg(inset)}`);const o=await p.screenshot({omitBackground:true});await p.close();return o};
const u32=n=>{const x=Buffer.alloc(4);x.writeUInt32BE(n);return x};
fs.writeFileSync(root+'/game/icon.png',await shot(0,512));
const ico=[];for(const n of[16,24,32,48,64,128,256])ico.push([n,await shot(0,n)]);
let off=6+16*ico.length;const head=Buffer.alloc(off);head.writeUInt16LE(1,2);head.writeUInt16LE(ico.length,4);
ico.forEach(([n,d],i)=>{const a=6+16*i;head[a]=head[a+1]=n%256;head.writeUInt16LE(1,a+4);head.writeUInt16LE(32,a+6);head.writeUInt32LE(d.length,a+8);head.writeUInt32LE(off,a+12);off+=d.length});
fs.writeFileSync(root+'/game/icon.ico',Buffer.concat([head,...ico.map(x=>x[1])]));
const parts=[];for(const[t,n]of[['icp4',16],['icp5',32],['ic11',32],['ic12',64],['ic07',128],['ic13',256],['ic08',256],['ic14',512],['ic09',512],['ic10',1024]]){const d=await shot(100,n);parts.push(Buffer.concat([Buffer.from(t),u32(d.length+8),d]))}
const all=Buffer.concat(parts);fs.writeFileSync(root+'/game/icon.icns',Buffer.concat([Buffer.from('icns'),u32(all.length+8),all]));await b.close()})();
