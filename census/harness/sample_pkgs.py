#!/usr/bin/env python3
"""Uniform random sample of SwiftPM packages from the Swift Package Index list.
Frame: SwiftPackageIndex/PackageList packages.json at fetch time. seed fixed. Draw in shuffled order,
accept the first N that pass the exclusions; every examined candidate and its outcome is recorded."""
import json, random, subprocess, sys, urllib.request, hashlib
SEED=20261128; N=int(sys.argv[1]) if len(sys.argv)>1 else 50
raw=urllib.request.urlopen("https://raw.githubusercontent.com/SwiftPackageIndex/PackageList/main/packages.json").read()
urls=json.loads(raw); print("frame size",len(urls),"sha256",hashlib.sha256(raw).hexdigest()[:16],file=sys.stderr)
random.Random(SEED).shuffle(urls)
def gh(path):
    r=subprocess.run(["gh","api",path],capture_output=True,text=True)
    return (r.returncode, json.loads(r.stdout) if r.returncode==0 and r.stdout.strip() else r.stderr)
acc=[];exam=[]
for u in urls:
    if len(acc)>=N: break
    nm=u.removeprefix("https://github.com/").removesuffix(".git").rstrip("/")
    if u.count("/")<4 or "github.com" not in u: exam.append((u,"not-github"));continue
    rc,j=gh("repos/"+nm)
    if rc!=0: exam.append((nm,"gone/404"));continue
    nm=j["full_name"]
    if j["fork"]: exam.append((nm,"fork"));continue
    if nm.lower().startswith("tombaldwin/"): exam.append((nm,"own"));continue
    if j["size"]>400000: exam.append((nm,"size>400MB"));continue
    rc,_=gh("repos/%s/contents/Package.swift"%nm)
    if rc!=0: exam.append((nm,"no-root-Package.swift"));continue
    acc.append({"repo":nm,"stars":j["stargazers_count"],"size_kb":j["size"],"archived":j["archived"],"pushed":j["pushed_at"],"branch":j["default_branch"]}); exam.append((nm,"ACCEPT"))
json.dump({"seed":SEED,"frame":"SwiftPackageIndex/PackageList packages.json","frame_size":len(urls),"examined":exam,"sample":acc},open(sys.argv[2],"w"),indent=1)
from collections import Counter; print(Counter(o for _,o in exam))
