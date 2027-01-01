// Which country lies upstream of which: follows every river of the map from source to mouth and notes where it crosses a border.
// A river that only runs along a border does not count: it must flow some 40 km through each side. Writes upstream.json.
const fs=require('fs'),dir=process.argv[2];const rd=f=>JSON.parse(fs.readFileSync(`${dir}/${f}`));
const feats=g=>g.features||g.geometries.map(x=>({properties:{},geometry:x}));
const lands=feats(rd('upstream_countries.json')).filter(f=>f.geometry).map(f=>({id:f.properties.ISO_A3_EH||f.properties.id,rings:(f.geometry.type==='Polygon'?[f.geometry.coordinates]:f.geometry.coordinates).flat()}))
  .map(c=>({...c,parts:c.rings.map(r=>({r,x0:Math.min(...r.map(p=>p[0])),x1:Math.max(...r.map(p=>p[0])),y0:Math.min(...r.map(p=>p[1])),y1:Math.max(...r.map(p=>p[1]))}))}));
const inside=([x,y],r)=>{let c=false;for(let i=0,j=r.length-1;i<r.length;j=i++){const[a,b]=r[i],[d,e]=r[j];if((b>y)!==(e>y)&&x<(d-a)*(y-b)/(e-b)+a)c=!c}return c};
const where=p=>{for(const c of lands){let n=false;for(const q of c.parts)if(p[0]>=q.x0&&p[0]<=q.x1&&p[1]>=q.y0&&p[1]<=q.y1&&inside(p,q.r))n=!n;if(n)return c.id}return''};
const km=(a,b)=>Math.hypot((a[0]-b[0])*Math.cos(a[1]*Math.PI/180),a[1]-b[1])*111;
// The lines are cut at borders and not all drawn downstream, so they are joined into networks first. Water flows toward the end nearer the sea.
const edges=[],nodes={},key=p=>p.map(v=>v.toFixed(1)).join();
for(const f of feats(rd('upstream_rivers.json')))if(f.geometry)for(const l of f.geometry.type==='LineString'?[f.geometry.coordinates]:f.geometry.coordinates){
  const len=l.slice(1).reduce((s,q,i)=>s+km(l[i],q),0),e={l,len,a:key(l[0]),b:key(l[l.length-1])};if(e.a===e.b)continue;edges.push(e);(nodes[e.a]??=[]).push(e);(nodes[e.b]??=[]).push(e)}
const at=k=>k.split(',').map(Number),sea=p=>[0,1,2,3,4,5,6,7].some(i=>!where([p[0]+.2*Math.cos(i*.785),p[1]+.2*Math.sin(i*.785)]));
const dist={},queue=Object.keys(nodes).filter(k=>sea(at(k))).map(k=>[0,k]);
while(queue.length){queue.sort((x,y)=>y[0]-x[0]);const[d,k]=queue.pop();if(k in dist)continue;dist[k]=d;for(const e of nodes[k]){const o=e.a===k?e.b:e.a;if(!(o in dist))queue.push([d+e.len,o])}}
const flow={},cross=(a,b,w)=>{if(a!==b)flow[a+'>'+b]=(flow[a+'>'+b]||0)+w};
for(const e of edges){if(dist[e.a]<dist[e.b]){e.l=e.l.slice().reverse();[e.a,e.b]=[e.b,e.a]}
  const runs=[];e.l.forEach((p,i)=>{const c=where(p),d=i?km(e.l[i-1],p):0,t=runs[runs.length-1];if(t&&t.c===c)t.km+=d;else runs.push({c,km:d})});
  e.runs=runs.filter(r=>r.c&&r.km>=30);for(let i=1;i<e.runs.length;i++)cross(e.runs[i-1].c,e.runs[i].c,Math.min(e.runs[i].km,e.runs[i-1].km))}
for(const e of edges)for(const o of nodes[e.b]||[])if(o!==e&&o.a===e.b&&e.runs.length&&o.runs.length){const x=e.runs[e.runs.length-1],y=o.runs[0];cross(x.c,y.c,Math.min(x.km,y.km))}
const out={};for(const k in flow){const[a,b]=k.split('>');if(flow[k]>2*(flow[b+'>'+a]||0))(out[b]??=[]).push(a)}
fs.writeFileSync(`${dir}/upstream.json`,JSON.stringify(out));
if(process.env.SHOW)console.log(Object.entries(flow).filter(([k])=>/SDN>ETH|ETH>SDN|SYR>IRQ|IRQ>SYR|TUR>SYR|SYR>TUR|TUR>IRQ|IRQ>TUR|AUT>HUN|HUN>AUT|SVK>HUN|MLI>NER|NER>NGA|GIN>MLI|CHN>LAO|LAO>CHN|ZMB>MOZ|CHN>IND|IND>CHN/.test(k)));
console.log('countries with a river from a neighbour:',Object.keys(out).length,'EGY',out.EGY,'SDN',out.SDN,'IRQ',out.IRQ,'PAK',out.PAK,'BGD',out.BGD,'KHM',out.KHM,'THA',out.THA,'PSE',out.PSE,'HUN',out.HUN,'NLD',out.NLD);
