#!/usr/bin/env python3
import json,glob,sys,random,math,collections
d=sys.argv[1]
def wil(k,n,z=1.96):
    if n==0: return (0,0,0)
    p=k/n; den=1+z*z/n; c=(p+z*z/(2*n))/den; h=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/den
    return (p,max(0,c-h),min(1,c+h))
def fmt(k,n):
    p,l,h=wil(k,n); return "%d/%d = %.0f%% [%.0f-%.0f]"%(k,n,100*p,100*l,100*h)
def boot(trees,num,den,B=2000):
    """cluster bootstrap over trees: ratio sum(num)/sum(den); trees = list of (num,den)"""
    N=sum(a for a,b in trees); D=sum(b for a,b in trees)
    if D==0 or not trees: return "n/a"
    r=random.Random(1); xs=[]
    for _ in range(B):
        s=[trees[r.randrange(len(trees))] for _ in trees]; dd=sum(b for a,b in s)
        if dd: xs.append(sum(a for a,b in s)/dd)
    xs.sort(); return "%d/%d = %.0f%% [%.0f-%.0f] (tree-bootstrap)"%(N,D,100*N/D,100*xs[int(.025*len(xs))],100*xs[int(.975*len(xs))])
J=[json.load(open(f)) for f in sorted(glob.glob(d+"/**/*.json",recursive=True))]
out=[]
def P(*a): out.append(" ".join(str(x) for x in a))
for kind,plat in [("package","mac"),("package","linux"),("app","mac")]:
    T=[j for j in J if j.get("kind")==kind and j.get("platform")==plat]
    if not T: continue
    P("\n## %s / %s: %d trees"%(kind,plat,len(T)))
    fatal=[j for j in T if j.get("fatal")]; P("clone failed:",len(fatal))
    T=[j for j in T if not j.get("fatal")]; n=len(T)
    for tier in ("tier0","tierZ"):
        ok=[j for j in T if isinstance(j.get(tier),dict) and j[tier].get("modules") is not None]
        P("\n### %s (%s)  trees with a result: %d/%d"%(tier,"manifest-less" if tier=="tier0" else "ZERO-EXECUTION",len(ok),n))
        def rootm(j): 
            ms=j[tier]["modules"]; return [m for m in ms if m.get("root",True) and m.get("kind") not in("macro","plugin","binaryTarget","systemLibrary") and not m.get("status","").startswith(("macro-impl","plugin","binary")) and (m.get("files") or 0)>0]
        allclean=[j for j in ok if rootm(j) and all(m["status"]=="clean" for m in rootm(j))]
        anyclean=[j for j in ok if any(m["status"]=="clean" for m in rootm(j))]
        none=[j for j in ok if rootm(j) and not any(m["status"]=="clean" for m in rootm(j))]
        P("trees: ALL root modules typed clean:",fmt(len(allclean),n)); P("trees: >=1 root module clean:",fmt(len(anyclean),n)); P("trees: NO root module clean (refused):",fmt(len(none),n))
        P("trees with no root swift modules found:",sum(1 for j in ok if not rootm(j)))
        P("modules (root) clean:",boot([(sum(m["status"]=="clean" for m in rootm(j)),len(rootm(j))) for j in ok],0,0))
        P("modules (root) with store records (clean or errors):",boot([(sum((m.get("records") or 0)>0 for m in rootm(j)),len(rootm(j))) for j in ok],0,0))
        P("files in clean root modules / all root files:",boot([(sum(m["files"] for m in rootm(j) if m["status"]=="clean"),sum(m["files"] for m in rootm(j))) for j in ok],0,0))
        P("files with no error diagnostic / all root files:",boot([(sum(m["files"]-(m.get("files_with_errors") or 0) for m in rootm(j) if m["status"] in("clean","errors")),sum(m["files"] for m in rootm(j))) for j in ok],0,0))
        c=collections.Counter()
        for j in ok:
            for m in rootm(j):
                if m["status"]=="clean": continue
                e=m.get("err") or {}
                cl=[k for k in("macro","bundle_module","generated") if e.get(k)]
                if e.get("nomodule"): cl.append("nomodule")
                if e.get("other"): cl.append("other-type-error")
                if not cl: cl=[m["status"] or "?"]
                for k in cl: c[k]+=1
        P("root-module failure classes (module may carry several):",dict(c))
        nm=collections.Counter()
        for j in ok:
            for m in rootm(j):
                for k,v in ((m.get("err") or {}).get("nomodule") or {}).items(): nm[k]+=1
        P("top missing modules:",nm.most_common(12))
        if tier=="tierZ":
            P("manifest declarative (no #if/loop/if/env/fs/computed/variables):",fmt(sum(1 for j in ok if (j["tierZ"].get("manifest") or {}).get("declarative")),n) if kind=="package" else "n/a (pbx is data)")
            fl=collections.Counter(f for j in ok for f in (j["tierZ"].get("manifest") or {}).get("flags",[])); P("manifest flags (trees):",dict(collections.Counter(f for j in ok for f in set((j["tierZ"].get("manifest") or {}).get("flags",[])))))
            P("lockfile present:",fmt(sum(1 for j in ok if j["tierZ"].get("lockfile")),n))
            fails=sum(1 for j in ok for v in (j["tierZ"].get("deps") or {}).get("log",{}).values() if v.startswith("FAIL")); tot=sum(len((j["tierZ"].get("deps") or {}).get("log",{})) for j in ok)
            P("dependency fetches failed:",fails,"of",tot,"; trees with unreadable dep manifest:",sum(1 for j in ok if (j["tierZ"].get("deps") or {}).get("unreadable_manifests")))
            P("trees whose root modules hit macro errors:",sum(1 for j in ok if any((m.get("err") or {}).get("macro") for m in rootm(j))),"; macro sites:",sum((m.get("err") or {}).get("macro",0) for j in ok for m in rootm(j)))
            P("Bundle.module sites:",sum((m.get("err") or {}).get("bundle_module",0) for j in ok for m in rootm(j)),"; generated-source-like sites:",sum((m.get("err") or {}).get("generated",0) for j in ok for m in rootm(j)))
            if kind=="app": P("missing source files (generated/absent):",sum(j["tierZ"].get("app_missing_sources",0) for j in ok),"; trees with any:",sum(1 for j in ok if j["tierZ"].get("app_missing_sources")),"; ObjC/C files seen:",sum(j["tierZ"].get("app_objc_files",0) for j in ok))
    # build tier
    B=[j for j in T if isinstance(j.get("build"),dict) and (j["build"].get("build") or j["build"].get("build_with_consent_flags"))]
    P("\n### build tier (%s): trees that attempted a build: %d/%d"%("swift build" if kind=="package" else "xcodebuild",len(B),n))
    if B:
        def bb(j): return j["build"].get("build_with_consent_flags") or j["build"]["build"]
        succ=[j for j in B if bb(j)["rc"]==0]; P("build success:",fmt(len(succ),n),"; of attempted:",fmt(len(succ),len(B)))
        if kind=="app":
            P("success needing consent flags (macro/plugin validation):",sum(1 for j in B if j["build"].get("build_with_consent_flags") and j["build"]["build_with_consent_flags"]["rc"]==0),"; unattended-without-flags success:",sum(1 for j in B if j["build"]["build"]["rc"]==0))
        P("reasons:",dict(collections.Counter(bb(j)["reason"] or "success" for j in B)))
        P("store produced (success trees):",fmt(sum(1 for j in succ if j["build"].get("store_dirs")),len(succ)) if succ else "n/a","; locations:",dict(collections.Counter(tuple(j["build"].get("store_dirs") or []) [:1] for j in succ)))
        if kind=="package":
            P("modules built (root):",boot([(sum(1 for m in j["build"].get("modules",{}).values() if m["built"]),len(j["build"].get("modules",{}))) for j in B],0,0))
        P("median build secs:",sorted(bb(j)["secs"] for j in B)[len(B)//2])
    nb=[j for j in T if j.get("build",{}).get("skipped")]; 
    P("tree timeouts:",sum(1 for j in T if j.get("tree_timeout_2700s")))
    F=[j["features"] for j in T if j.get("features")]
    P("\n### consent features (static + observed)")
    P("trees with manifest plugin decl:",sum(f.get("manifest_plugin_decl",0) for f in F),"| macro decl:",sum(f.get("manifest_macro_decl",0) for f in F),"| swift-syntax pinned:",sum(1 for f in F if f.get("swift_syntax_pinned")),"| run-script phases >0:",sum(1 for f in F if f.get("run_script_phases")),"| userscriptsandbox YES:",sum(1 for f in F if f.get("user_script_sandboxing_YES_configs")))
    P("checkout third-party macros observed (build):",sum(1 for j in T if (j.get("build") or {}).get("checkout_macros")),"| plugins:",sum(1 for j in T if (j.get("build") or {}).get("checkout_plugins")))
print("\n".join(out))
