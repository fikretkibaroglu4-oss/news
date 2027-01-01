// Packs GeoJSON into map.bin (float32/uint32 LE) + map.json (index). Positions are longitude and latitude in degrees;
// the game projects them onto a sphere, so long edges and large triangles are divided to follow its curve.
const fs=require('fs'),path=require('path');const earcutM=require('earcut');const earcut=earcutM.default||earcutM;
const [,,C,OUT]=process.argv;const U=11.12;// map units (10 km) in one degree
const STEP=2.5;// longest edge in degrees. The rule looks at one edge alone, so neighbours always divide a shared edge alike.
const span=(a,b)=>Math.hypot((a[0]-b[0])*Math.max(.3,Math.cos((a[1]+b[1])*Math.PI/360)),a[1]-b[1]);
function divide(line){const out=[line[0]];for(let i=1;i<line.length;i++){const a=line[i-1],b=line[i],n=Math.max(1,2**Math.ceil(Math.log2(span(a,b)/STEP)));for(let k=1;k<=n;k++)out.push(k===n?b:[a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n])}return out}
const ring=r=>{const d=divide(r.map(pt));d.pop();return d};
// Land is cut along every fifth degree before it becomes triangles. That keeps them small enough for the sphere and lets each one belong to a square.
const CUT=5;
function half(r,axis,at,above){const out=[];for(let i=0,j=r.length-1;i<r.length;j=i++){const a=r[j],b=r[i],ina=above?a[axis]>=at:a[axis]<=at,inb=above?b[axis]>=at:b[axis]<=at;
  if(ina!==inb){const [p,q]=a[0]<b[0]||(a[0]===b[0]&&a[1]<b[1])?[a,b]:[b,a],t=(at-p[axis])/(q[axis]-p[axis]),o=1-axis,c=[0,0];c[axis]=at;c[o]=p[o]+(q[o]-p[o])*t;out.push(c)}// worked out from the same end on both sides, so neighbours meet exactly
  if(inb)out.push(b)}return out.length>2?out:null}
const flatArea=(f,T)=>{let s=0;for(let i=0;i<T.length;i+=3){const[a,b,c]=[2*T[i],2*T[i+1],2*T[i+2]];s+=Math.abs((f[b]-f[a])*(f[c+1]-f[a+1])-(f[c]-f[a])*(f[b+1]-f[a+1]))/2}return s};
let rough=0;
function triangles(rings,give){// give(flat coordinates, indices) for every piece
  const ends=(R,k)=>[Math.floor(Math.min(...R[0].map(q=>q[k]))/CUT),Math.ceil(Math.max(...R[0].map(q=>q[k]))/CUT)];
  const [x0,x1]=ends(rings,0);for(let x=x0;x<Math.max(x1,x0+1);x++){const strip=rings.map(r=>half(r,0,x*CUT,true)).map(r=>r&&half(r,0,(x+1)*CUT,false));if(!strip[0])continue;
    const [y0,y1]=ends(strip,1);for(let y=y0;y<Math.max(y1,y0+1);y++){const piece=strip.map(r=>r&&half(r,1,y*CUT,true)).map(r=>r&&half(r,1,(y+1)*CUT,false));if(!piece[0])continue;
      const flat=[],holes=[];piece.forEach((r,i)=>{if(!r||Math.abs(area(r))<1e-9)return;if(i)holes.push(flat.length/2);r.forEach(q=>flat.push(q[0],q[1]))});if(flat.length<6)continue;
      const T=earcut(flat,holes),want=piece.reduce((s,r,i)=>s+(r?(i?-1:1)*Math.abs(area(r)):0),0);if(Math.abs(flatArea(flat,T)-want)>1e-3+want*.01)rough++;give(flat,T)}}}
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
const out={version:3,source:'Natural Earth 5.1.1 admin-0 1:10m (default edition; Crimea, Somaliland and Northern Cyprus merged into Ukraine, Somalia and Cyprus)',projection:'none: longitude and latitude in degrees; label radius and area in units of 10 km',countries:{},capitals:{}};
for(const f of feats(rd('world.json'))){const id=f.properties.id;const g=f.geometry;if(!id||!g)continue;const polys=(g.type==='Polygon'?[g.coordinates]:g.coordinates).map(p=>p.map(ring));
  const V=[],R=[];let big=null,ba=0,tot=0;const cap=(caps[id]||[])[0];const home=cap&&polys.some(p=>near(p,cap))?p=>near(p,cap):()=>true;let bb=[1e9,1e9,-1e9,-1e9];
  for(const p of polys){p.forEach(r=>{R.push(r.length);r.forEach(q=>{V.push(q[0],q[1]);bb=[Math.min(bb[0],q[0]),Math.min(bb[1],q[1]),Math.max(bb[2],q[0]),Math.max(bb[3],q[1])]})});
    const a=size(p[0]);tot+=a;if(a>ba&&home(p)){ba=a;big=p}}
  const l=place(big);
  // main bbox frames the largest landmass plus anything at least 15% of its size
  let mb=[1e9,1e9,-1e9,-1e9];for(const p of polys)if(size(p[0])>=ba*.15&&home(p))for(const q of p[0])mb=[Math.min(mb[0],q[0]),Math.min(mb[1],q[1]),Math.max(mb[2],q[0]),Math.max(mb[3],q[1])];
  out.countries[id]={v:push(new Float32Array(V)),r:push(new Uint32Array(R)),label:id==='ATA'?[20,-80.5,l[2]]:l.map(x=>+x.toFixed(3)),bbox:bb.map(x=>+x.toFixed(2)),frame:mb.map(x=>+x.toFixed(2)),area:+tot.toFixed(2)}}
// Lines are stored as the game draws them: four corners for every segment. UV is the direction of the segment; its length is
// one plus a number: for rivers the rank, for borders the distance from the start of the line in map units, which spaces the dashes.
const order=Object.keys(out.countries);const lines=f=>feats(rd(f)).filter(x=>x.geometry).flatMap(x=>(x.geometry.type==='LineString'?[x.geometry.coordinates]:x.geometry.coordinates).map(l=>({p:x.properties,l:divide(l.map(pt))})));
// One level of detail is cut into squares, so that the game draws only those in view: [west, south] of each square, the middle and
// half width of what it holds as an angle, and its own piece of every layer.
function square(at,cells){const k=Math.floor(Math.min(at[0]+180,359.99)/cells)+','+Math.floor(Math.min(at[1]+90,179.99)/cells);return k}
function quads(list,cells,into,kind){for(const {l,rank}of list){let at=0;for(let i=1;i<l.length;i++){const a=l[i-1],b=l[i],d=Math.hypot(b[0]-a[0],b[1]-a[1]);
  if(!d||(Math.abs(a[0])>179.99&&a[0]===b[0])||(a[1]<-89.99&&b[1]<-89.99))continue;// no line where the data is merely cut, at the date line and the South Pole
  const e=[(b[0]-a[0])/d,(b[1]-a[1])/d],n=at;at+=span(a,b)*U;const [m,k]=rank===undefined?[1+n,1+at]:[1+rank,1+rank];
  const c=into(square([(a[0]+b[0])/2,(a[1]+b[1])/2],cells));const q=c[kind]||(c[kind]={v:[],uv:[]});
  q.v.push(...a,...a,...b,...b);q.uv.push(e[0]*m,e[1]*m,e[0]*m,e[1]*m,e[0]*k,e[1]*k,e[0]*k,e[1]*k)}}}
const ball=(x,y)=>{const a=x*Math.PI/180,b=y*Math.PI/180;return[Math.cos(b)*Math.cos(a),Math.cos(b)*Math.sin(a),Math.sin(b)]};
// Disputed: within 4 km of a line Natural Earth marks as disputed, undecided or a line of control, or on the edge of Western Sahara.
const open=lines('disputed.json').map(x=>x.l).concat(feats(rd('world.json')).filter(f=>f.properties.id==='ESH').flatMap(f=>(f.geometry.type==='Polygon'?[f.geometry.coordinates]:f.geometry.coordinates).flatMap(p=>p.map(r=>r.map(pt)))));
const cell=new Map();for(const l of open)for(let i=1;i<l.length;i++){const [a,b]=[l[i-1],l[i]];for(let x=Math.floor(Math.min(a[0],b[0])-.05);x<=Math.max(a[0],b[0])+.05;x++)for(let y=Math.floor(Math.min(a[1],b[1])-.05);y<=Math.max(a[1],b[1])+.05;y++){const k=x+','+y;if(!cell.has(k))cell.set(k,[]);cell.get(k).push([a,b])}}
const close=(q,near)=>(cell.get(Math.floor(q[0])+','+Math.floor(q[1]))||[]).some(([a,b])=>{const k=Math.cos(q[1]*Math.PI/180),dx=(b[0]-a[0])*k,dy=b[1]-a[1],t=Math.max(0,Math.min(1,dx||dy?((q[0]-a[0])*k*dx+(q[1]-a[1])*dy)/(dx*dx+dy*dy):0));return Math.hypot((q[0]-a[0])*k-t*dx,q[1]-a[1]-t*dy)<near});
function kinds(file,near){const coast=[],settled=[],disputed=[];
  for(const {p,l}of lines(file)){if(p.TYPE!=='inner'){coast.push({l});continue}
    let part=[l[0]],was=null;for(let i=1;i<l.length;i++){const is=close([(l[i-1][0]+l[i][0])/2,(l[i-1][1]+l[i][1])/2],near);if(was!==null&&is!==was){(was?disputed:settled).push({l:part});part=[l[i-1]]}part.push(l[i]);was=is}(was?disputed:settled).push({l:part})}
  return{coast,border:settled,disputed}}
// Only names most people know: regional names of the same river and minor ranges would clutter the map.
const DROP=new Set(['Kagera','Ucayali','Tongtian','Jinsha','Maquan','Yarlung','Selenga','Angara','Lualaba','Argun','Grande','Kasai','Uele','Mamoré','Peace','Ubangi','Betpak-Dala','Caatinga','Siwalik Hills','Punjab','Western Plateau','Iberian Peninsula','Mato Grosso Plateau','Coast Mountains','Cascade Range','Stanovoy Range']);
const CALL={'Paraná River':'Paraná','Negro':'Rio Negro','Pamir mountains':'Pamirs',"Rub' al Khali":'Rub’ al-Khali'};
const rivers=lines('rivers.json');
// The levels, finest first. `until` is the zoom from which a level is too coarse, in pixels for 10 km: an error stays below one pixel.
const LEVELS=[{w:'world.json',l:'lines.json',near:.036,cells:15,until:1e9,keep:0},{w:'world1.json',l:'lines1.json',near:.05,cells:30,until:4,keep:.02},{w:'world2.json',l:'lines2.json',near:.09,cells:30,until:1.3,keep:.07}];
const thin=(l,t)=>{// keeps a river's course within t degrees
  if(!t||l.length<3)return l;const on=new Set([0,l.length-1]),todo=[[0,l.length-1]];while(todo.length){const[a,b]=todo.pop();let far=-1,d=t;for(let i=a+1;i<b;i++){const dx=l[b][0]-l[a][0],dy=l[b][1]-l[a][1],u=Math.max(0,Math.min(1,(dx||dy)?((l[i][0]-l[a][0])*dx+(l[i][1]-l[a][1])*dy)/(dx*dx+dy*dy):0)),e=Math.hypot(l[i][0]-l[a][0]-u*dx,l[i][1]-l[a][1]-u*dy);if(e>d){d=e;far=i}}if(far>0){on.add(far);todo.push([a,far],[far,b])}}return divide(l.filter((q,i)=>on.has(i)))};
out.levels=LEVELS.map(L=>{const cells={},into=k=>cells[k]||(cells[k]={});let tt=0;
  for(const f of feats(rd(L.w))){const n=order.indexOf(f.properties.id),g=f.geometry;if(n<0||!g)continue;
    for(const p of(g.type==='Polygon'?[g.coordinates]:g.coordinates))triangles(p.map(ring),(flat,T)=>{if(!T.length)return;tt+=T.length/3;
      let m=[0,0];for(let i=0;i<flat.length;i+=2)m=[m[0]+flat[i],m[1]+flat[i+1]];const c=into(square([m[0]*2/flat.length,m[1]*2/flat.length],L.cells)),q=c.fill||(c.fill={v:[],uv:[],i:[]}),b=q.v.length/2;
      for(let i=0;i<flat.length;i+=2){q.v.push(flat[i],flat[i+1]);q.uv.push(n,0)}for(const t of T)q.i.push(t+b)})}
  for(const [kind,list]of Object.entries(kinds(L.l,L.near)))quads(list,L.cells,into,kind);
  quads(rivers.map(({p,l})=>({l:thin(l,L.keep),rank:Math.max(1,p.scalerank)})),L.cells,into,'river');
  const squares=Object.keys(cells).sort().map(k=>{const c=cells[k],s={};let all=[];for(const kind of['fill','coast','border','disputed','river']){const q=c[kind];if(!q)continue;all=all.concat(q.v);s[kind]={v:push(new Float32Array(q.v)),uv:push(new Float32Array(q.uv)),...(q.i?{i:push(new Uint32Array(q.i))}:{})}}
    let m=[0,0,0];for(let i=0;i<all.length;i+=2){const p=ball(all[i],all[i+1]);m=[m[0]+p[0],m[1]+p[1],m[2]+p[2]]}const d=Math.hypot(...m);m=m.map(x=>x/d);let r=1;for(let i=0;i<all.length;i+=2){const p=ball(all[i],all[i+1]);r=Math.min(r,p[0]*m[0]+p[1]*m[1]+p[2]*m[2])}
    return{at:m.map(x=>+x.toFixed(5)),r:+(Math.acos(r)+.002).toFixed(4),...s}});
  console.log(L.w,'squares',squares.length,'land triangles',tt,'line triangles',squares.reduce((s,c)=>s+['coast','border','disputed','river'].reduce((t,k)=>t+(c[k]?c[k].v[1]/4:0),0),0));
  return{until:L.until,squares}});if(rough)console.log('pieces whose triangles miss their area by over a hundredth:',rough);
// Which country lies where, four values to a degree, from the south-west: the index of the country plus one, or 0 for the sea. Names are placed with it.
{const W=1440,H=720,grid=new Uint8Array(W*H);for(const f of feats(rd('world1.json'))){const n=order.indexOf(f.properties.id),g=f.geometry;if(n<0||!g)continue;
  for(const p of(g.type==='Polygon'?[g.coordinates]:g.coordinates)){const y0=Math.min(...p[0].map(q=>q[1])),y1=Math.max(...p[0].map(q=>q[1]));
    for(let j=Math.max(0,Math.floor((y0+90)*4));j<=Math.min(H-1,Math.ceil((y1+90)*4));j++){const y=(j+.5)/4-90,xs=[];for(const r of p)for(let i=0,k=r.length-1;i<r.length;k=i++){const a=r[i],b=r[k];if((a[1]>y)!==(b[1]>y))xs.push(a[0]+(y-a[1])*(b[0]-a[0])/(b[1]-a[1]))}xs.sort((a,b)=>a-b);
      for(let m=0;m+1<xs.length;m+=2)for(let i=Math.max(0,Math.ceil((xs[m]+180)*4-.5));i<W&&(i+.5)/4-180<=xs[m+1];i++)grid[j*W+i]=n+1}}}
out.grid=push(grid)}
out.cities=feats(rd('cities.json')).map(f=>{const q=f.geometry.coordinates,p=f.properties;return[p.name,+q[0].toFixed(3),+q[1].toFixed(3),p.rank,out.countries[p.id]?p.id:'',p.pop]}).sort((a,b)=>a[3]-b[3]||b[5]-a[5]).map(c=>c.slice(0,5));
// A river carries its name once, halfway along its longest stretch.
const named={};for(const {p,l}of rivers){const n=p.scalerank<=3&&p.name;if(!n||/Delta|Branch|Protoka|Canal|Bratul/.test(n))continue;const len=l.slice(1).reduce((s,q,i)=>s+span(l[i],q),0);if(!named[n]||len>named[n].len)named[n]={len,q:l[l.length>>1],rank:Math.max(1,p.scalerank)}}
out.rivers=Object.entries(named).filter(([n,x])=>x.len>4&&!DROP.has(n)).map(([n,x])=>[CALL[n]||n,+x.q[0].toFixed(2),+x.q[1].toFixed(2),x.rank]).sort((a,b)=>a[3]-b[3]);
out.lands=feats(rd('lands.json')).filter(f=>f.geometry&&f.geometry.coordinates[1]>-60&&!DROP.has(f.properties.name)).map(f=>[CALL[f.properties.name]||f.properties.name,+f.geometry.coordinates[0].toFixed(2),+f.geometry.coordinates[1].toFixed(2),f.properties.rank]).sort((a,b)=>a[3]-b[3]);
for(const a in caps)if(out.countries[a])out.capitals[a]=caps[a];
const LV=[],LI=[];for(const f of feats(rd('lakes.json'))){const g=f.geometry;if(!g)continue;for(const poly of(g.type==='Polygon'?[g.coordinates]:g.coordinates)){const flat=[],holes=[];poly.forEach((r,i)=>{if(i)holes.push(flat.length/2);ring(r).forEach(q=>flat.push(...q))});const b=LV.length/2;LV.push(...flat);earcut(flat,holes).forEach(t=>LI.push(t+b))}}
out.lakes={v:push(new Float32Array(LV)),i:push(new Uint32Array(LI))};
const SEA={"Drake Passage":[-64.5,-59],"Bellingshausen Sea":[-84,-70.3]};   // the middle of the shape lies on or against land
out.seas=feats(rd('marine.json')).filter(f=>f.geometry).map(f=>{const q=pt(f.geometry.type==='MultiPoint'?f.geometry.coordinates[0]:f.geometry.coordinates);const s=SEA[f.properties.name_en];if(s)q.splice(0,2,...s);return[f.properties.name_en,+q[0].toFixed(1),+q[1].toFixed(1),f.properties.scalerank]}).sort((a,b)=>a[3]-b[3]);
fs.writeFileSync(path.join(OUT,'map.bin'),Buffer.concat(bufs));fs.writeFileSync(path.join(OUT,'map.json'),JSON.stringify(out));
const ids=Object.keys(out.countries);console.log('units',ids.length,'playable',ids.filter(i=>!['ESH','VAT','ATA','ZZZ'].includes(i)).length,'rivers',out.rivers.length,'cities',out.cities.length,'bytes',off);
console.log('no capital point:',ids.filter(i=>!out.capitals[i]).join(' '),'| several:',ids.filter(i=>(out.capitals[i]||[]).length>1).join(' '));
