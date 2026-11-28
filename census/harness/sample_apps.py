#!/usr/bin/env python3
"""Frame: GitHub repos language:swift stars>=50 fork:false (enumerated by created-date windows, each <=1000 results),
shuffled with a fixed seed; drawn in order; classified by git tree; the first N Xcode-APP repos are the sample."""
import json, random, subprocess, sys, time, datetime as dt, re
SEED=20261128; N=int(sys.argv[1]); OUT=sys.argv[2]
def gh(args):
    for i in range(6):
        r=subprocess.run(["gh","api"]+args,capture_output=True,text=True)
        if r.returncode==0: return json.loads(r.stdout)
        if "rate limit" in r.stderr.lower() or "403" in r.stderr: time.sleep(40); continue
        return None
    return None
def search(q,page):
    time.sleep(2.2)
    return gh(["-X","GET","search/repositories","-f","q="+q,"-f","per_page=100","-f","page=%d"%page,"-f","sort=stars","-f","order","desc"] if False else ["-X","GET","search/repositories","-f","q="+q,"-f","per_page=100","-f","page=%d"%page])
base="language:swift stars:>=50 fork:false "
repos={}
def window(a,b):
    q=base+"created:%s..%s"%(a.isoformat(),b.isoformat())
    j=search(q,1); tc=j["total_count"]
    if tc>1000 and a<b:
        mid=a+(b-a)//2
        window(a,mid); window(mid+dt.timedelta(days=1),b); return
    for p in range(1,(min(tc,1000)+99)//100+1):
        j=j if p==1 else search(q,p)
        for it in j["items"]: repos[it["full_name"]]=it
    print(a,b,tc,len(repos),file=sys.stderr)
window(dt.date(2014,6,1),dt.date(2026,11,28))
names=sorted(repos); print("frame enumerated",len(names),file=sys.stderr)
random.Random(SEED).shuffle(names)
acc=[];exam=[]
for nm in names:
    if len(acc)>=N: break
    it=repos[nm]
    if nm.lower().startswith("tombaldwin/"): exam.append((nm,"own"));continue
    if it["size"]>400000: exam.append((nm,"size>400MB"));continue
    t=gh(["repos/%s/git/trees/%s?recursive=1"%(nm,it["default_branch"])])
    if not t: exam.append((nm,"tree-unreadable"));continue
    paths=[x["path"] for x in t["tree"]]
    xp=[p for p in paths if re.search(r"\.xcodeproj/project\.pbxproj$",p)]
    gen=[p for p in paths if re.search(r"(^|/)(project\.yml|Project\.swift)$",p)]
    pk=[p for p in paths if p=="Package.swift"]
    cls=None
    if xp:
        # need an application target
        app=False
        for p in xp[:6]:
            raw=subprocess.run(["gh","api","repos/%s/contents/%s"%(nm,p),"-H","Accept: application/vnd.github.raw"],capture_output=True,text=True).stdout
            if "com.apple.product-type.application" in raw: app=True;break
        cls="XCODE-APP" if app else "xcodeproj-no-app-target"
    elif gen: cls="generator-only"
    elif pk: cls="spm-only"
    else: cls="no-project"
    exam.append((nm,cls))
    if cls=="XCODE-APP": acc.append({"repo":nm,"stars":it["stargazers_count"],"size_kb":it["size"],"archived":it["archived"],"pushed":it["pushed_at"],"branch":it["default_branch"],"xcodeprojs":xp[:6]})
json.dump({"seed":SEED,"frame":"github search language:swift stars>=50 fork:false, enumerated","frame_size":len(names),"examined":exam,"sample":acc},open(OUT,"w"),indent=1)
from collections import Counter; print(Counter(o for _,o in exam))
