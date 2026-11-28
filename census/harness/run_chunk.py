#!/usr/bin/env python3
"""run_chunk.py <sample.json> <kind> <plat> <idx> <size> <outdir>"""
import json,os,subprocess,sys,signal
sample,kind,plat,idx,size,outd=sys.argv[1:7]; idx=int(idx);size=int(size)
s=json.load(open(sample))["sample"][idx*size:(idx+1)*size]; os.makedirs(outd,exist_ok=True)
here=os.path.dirname(os.path.abspath(__file__))
for t in s:
    out=os.path.join(outd,t["repo"].replace("/","__")+"."+plat+".json")
    p=subprocess.Popen([sys.executable,"-I",here+"/census.py",t["repo"],kind,out,plat],start_new_session=True)
    try: p.wait(timeout=2700)
    except subprocess.TimeoutExpired:
        os.killpg(p.pid,signal.SIGKILL); p.wait()
        try: j=json.load(open(out))
        except Exception: j={"repo":t["repo"],"kind":kind,"platform":plat}
        j["tree_timeout_2700s"]=True; json.dump(j,open(out,"w"),indent=1)
    print("done",t["repo"],flush=True)
