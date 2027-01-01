// Packs GeoJSON into map.bin (float32/uint32 LE) + map.json (index). Positions are longitude and latitude in degrees;
// the game projects them onto a sphere, so long edges and large triangles are divided to follow its curve.
const fs=require('fs'),path=require('path');const earcutM=require('earcut');const earcut=earcutM.default||earcutM;
const [,,C,OUT]=process.argv;const U=11.12;// map units (10 km) in one degree
const STEP=2.5;// longest edge in degrees. The rule looks at one edge alone, so neighbours always divide a shared edge alike.
const span=(a,b)=>Math.hypot((a[0]-b[0])*Math.max(.3,Math.cos((a[1]+b[1])*Math.PI/360)),a[1]-b[1]);
function divide(line){const out=[line[0]];for(let i=1;i<line.length;i++){const a=line[i-1],b=line[i],n=Math.max(1,2**Math.ceil(Math.log2(span(a,b)/STEP)));for(let k=1;k<=n;k++)out.push(k===n?b:[a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n])}return out}
const ring=r=>{const d=divide(r.map(pt));d.pop();return d};
function refine(V,I){// splits every edge longer than STEP at its middle until none is left
  const mid=new Map(),P=i=>[V[2*i],V[2*i+1]],m=(a,b)=>{const k=a<b?a*1e6+b:b*1e6+a;if(!mid.has(k)){mid.set(k,V.length/2);V.push((V[2*a]+V[2*b])/2,(V[2*a+1]+V[2*b+1])/2)}return mid.get(k)};
  let todo=[];for(let i=0;i<I.length;i+=3)todo.push([I[i],I[i+1],I[i+2]]);const done=[];
  while(todo.length){let [a,b,c]=todo.pop();const long=(x,y)=>span(P(x),P(y))>STEP;let f=[long(a,b),long(b,c),long(c,a)],n=f.filter(Boolean).length;
    if(!n){done.push(a,b,c);continue}
    while(!(f[0]&&(n!==2||f[1]))){[a,b,c]=[b,c,a];f=[f[1],f[2],f[0]]}
    const ab=m(a,b);if(n===1)todo.push([a,ab,c],[ab,b,c]);else if(n===2){const bc=m(b,c);todo.push([ab,b,bc],[a,ab,bc],[a,bc,c])}else{const bc=m(b,c),ca=m(c,a);todo.push([a,ab,ca],[ab,b,bc],[ca,bc,c],[ab,bc,ca])}}
  return done}
const rd=f=>JSON.parse(fs.readFileSync(path.join(C,f)));const feats=g=>g.features||g.geometries.map(x=>({geometry:x,properties:{}}));
const bufs=[];let off=0;const push=a=>{const b=Buffer.from(a.buffer,a.byteOffset,a.byteLength);bufs.push(b);const o=off;off+=b.length;return [o,a.length]};
const pt=p=>[p[0],p[1]];
const area=r=>{let a=0;for(let i=0,j=r.length-1;i<r.length;j=i++)a+=(r[j][0]*r[i][1]-r[i][0]*r[j][1]);return a/2};
function inside(x,y,poly){let c=false;for(const r of poly)for(let i=0,j=r.length-1;i<r.length;j=i++){const[a,b]=r[i],[d,e]=r[j];if((b>y)!==(e>y)&&x<(d-a)*(y-b)/(e-b)+a)c=!c}return c}
function dist(x,y,poly){let m=1e18;for(const r of poly)for(let i=0,j=r.length-1;i<r.length;j=i++){let[a,b]=r[i],[d,e]=r[j];let dx=d-a,dy=e-b,t=dx||dy?((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy):0;t=Math.max(0,Math.min(1,t));m=Math.min(m,Math.hypot(x-a-t*dx,y-b-t*dy))}return m}
function label(poly){// grid search + refinement for the pole of inaccessibility
  let xs=poly[0].map(p=>p[0]),ys=poly[0].map(p=>p[1]);let x0=Math.min(...xs),x1=Math.max(...xs),y0=Math.min(...ys),y1=Math.max(...ys);let best=[(x0+x1)/2,(y0+y1)/2,-1],w=x1-x0,h=y1-y0,cx=best[0],cy=best[1];
  for(let k=0;k<6;k++){const n=k?8:20;for(let i=0;i<=n;i++)for(let j=0;j<=n;j++){const x=cx-w/2+w*i/n,y=cy-h/2+h*j/n;if(inside(x,y,poly)){const d=dist(x,y,poly);if(d>best[2])best=[x,y,d]}}cx=best[0];cy=best[1];w/=3.5;h/=3.5}return best}
// Capitals are read first: a country's label and frame belong to the landmass its capital stands on, not to a distant territory.
const fix={SDS:'SSD',KOS:'XKX',PSX:'PSE'},caps={};for(const f of feats(rd('caps.json'))){const p=f.properties,a=fix[p.adm0_a3]||p.adm0_a3,q=pt(f.geometry.coordinates);(caps[a]=caps[a]||[]).push({name:p.name,x:+q[0].toFixed(3),y:+q[1].toFixed(3),lat:+p.latitude.toFixed(3),lon:+p.longitude.toFixed(3)})}
const size=r=>{const la=r.reduce((s,q)=>s+q[1],0)/r.length;return Math.abs(area(r))*U*U*Math.cos(la*Math.PI/180)};
const place=poly=>{// the widest spot, measured on the ground: degrees of longitude shrink toward the poles
  const k=Math.cos(poly[0].reduce((s,q)=>s+q[1],0)/poly[0].length*Math.PI/180),l=label(poly.map(r=>r.map(q=>[q[0]*k*U,q[1]*U])));return [l[0]/k/U,l[1]/U,l[2]]};
const near=(poly,c)=>inside(c.x,c.y,poly)||poly[0].some(q=>Math.hypot((q[0]-c.x)*Math.cos(c.y*Math.PI/180),q[1]-c.y)*U<60);
const out={version:1,source:'Natural Earth 5.1.1 admin-0 1:10m (default edition; Crimea, Somaliland and Northern Cyprus merged into Ukraine, Somalia and Cyprus)',projection:'none: longitude and latitude in degrees; label radius and area in units of 10 km',countries:{},capitals:{}};
let tv=0,tt=0;
for(const f of feats(rd('world.json'))){const id=f.properties.id;const g=f.geometry;if(!id||!g)continue;const polys=(g.type==='Polygon'?[g.coordinates]:g.coordinates).map(p=>p.map(ring));
  const V=[],I=[],R=[];let big=null,ba=0,tot=0;const cap=(caps[id]||[])[0];const home=cap&&polys.some(p=>near(p,cap))?p=>near(p,cap):()=>true;let bb=[1e9,1e9,-1e9,-1e9];
  for(const p of polys){const flat=[],holes=[];p.forEach((r,i)=>{if(i)holes.push(flat.length/2);R.push(r.length);r.forEach(q=>{flat.push(q[0],q[1]);bb=[Math.min(bb[0],q[0]),Math.min(bb[1],q[1]),Math.max(bb[2],q[0]),Math.max(bb[3],q[1])]})});
    const base=V.length/2;for(const t of earcut(flat,holes))I.push(t+base);for(const v of flat)V.push(v);const a=size(p[0]);tot+=a;if(a>ba&&home(p)){ba=a;big=p}}
  const l=place(big);const fine=refine(V,I);I.length=0;for(const t of fine)I.push(t);tv+=V.length/2;tt+=I.length/3;
  // main bbox frames the largest landmass plus anything at least 15% of its size
  let mb=[1e9,1e9,-1e9,-1e9];for(const p of polys)if(size(p[0])>=ba*.15&&home(p))for(const q of p[0])mb=[Math.min(mb[0],q[0]),Math.min(mb[1],q[1]),Math.max(mb[2],q[0]),Math.max(mb[3],q[1])];
  out.countries[id]={v:push(new Float32Array(V)),i:push(new Uint32Array(I)),r:push(new Uint32Array(R)),label:l.map(x=>+x.toFixed(3)),bbox:bb.map(x=>+x.toFixed(2)),frame:mb.map(x=>+x.toFixed(2)),area:+tot.toFixed(2)}}
const P=[],L=[];for(const f of feats(rd('inner.json'))){const g=f.geometry;if(!g)continue;for(const l of(g.type==='LineString'?[g.coordinates]:g.coordinates)){const d=divide(l.map(pt));L.push(d.length);d.forEach(q=>P.push(...q))}}
out.borders={v:push(new Float32Array(P)),l:push(new Uint32Array(L))};
for(const a in caps)if(out.countries[a])out.capitals[a]=caps[a];
const LV=[],LI=[];for(const f of feats(rd('lakes.json'))){const g=f.geometry;if(!g)continue;for(const poly of(g.type==='Polygon'?[g.coordinates]:g.coordinates)){const flat=[],holes=[];poly.forEach((r,i)=>{if(i)holes.push(flat.length/2);ring(r).forEach(q=>flat.push(...q))});const b=LV.length/2;LV.push(...flat);earcut(flat,holes).forEach(t=>LI.push(t+b))}}
out.lakes={v:push(new Float32Array(LV)),i:push(new Uint32Array(LI))};
out.seas=feats(rd('marine.json')).filter(f=>f.geometry).map(f=>{const q=pt(f.geometry.type==='MultiPoint'?f.geometry.coordinates[0]:f.geometry.coordinates);return[f.properties.name_en,+q[0].toFixed(1),+q[1].toFixed(1),f.properties.scalerank]}).sort((a,b)=>a[3]-b[3]);
fs.writeFileSync(path.join(OUT,'map.bin'),Buffer.concat(bufs));fs.writeFileSync(path.join(OUT,'map.json'),JSON.stringify(out));
const ids=Object.keys(out.countries);console.log('units',ids.length,'playable',ids.filter(i=>!['ESH','VAT','ATA','ZZZ'].includes(i)).length,'verts',tv,'tris',tt,'border pts',P.length/2,'bytes',off);
console.log('no capital point:',ids.filter(i=>!out.capitals[i]).join(' '),'| several:',ids.filter(i=>(out.capitals[i]||[]).length>1).join(' '));
