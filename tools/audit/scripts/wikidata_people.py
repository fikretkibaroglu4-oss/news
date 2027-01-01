import sys; sys.path.insert(0,'/home/user/news/tools/data')
import people,time
for n,w in people.WHERE.items():
    a=time.time()
    try: r=people.ask(w%{"isos":'"DEU"',"day":people.DAY,"runs":people.RUNS,"alive":people.ALIVE,"labels":people.LABELS})
    except Exception as e: print(n,'ERR',str(e)[:200]); continue
    print(n,len(r),round(time.time()-a,1)); [print('  ',str(x)[:210]) for x in r[:5]]
