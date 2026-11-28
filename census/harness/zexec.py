"""Zero-execution typing tier (Tier Z) + manifest-less tier (Tier 0).
Nothing here executes the tree's manifest, plugins, macros or scripts: manifests / pbxproj are read as DATA,
dependencies are fetched with git (no hooks), and only `swiftc -emit-module` (compiler only) runs per module.
Rough reader: handles literal `.target(...)`-style manifests; flags anything it cannot read as declarative."""
import json, os, re, subprocess, sys, time, shutil, plistlib, glob

def run(cmd, cwd=None, timeout=300, env=None):
    t=time.time()
    try:
        p=subprocess.run(cmd,cwd=cwd,capture_output=True,text=True,timeout=timeout,env=env,errors="replace")
        return p.returncode,p.stdout,p.stderr,False,time.time()-t
    except subprocess.TimeoutExpired as e:
        return -9,(e.stdout or b"").decode("utf8","replace") if isinstance(e.stdout,bytes) else (e.stdout or ""),(e.stderr or b"").decode("utf8","replace") if isinstance(e.stderr,bytes) else (e.stderr or ""),True,time.time()-t
GITENV=dict(os.environ,GIT_TERMINAL_PROMPT="0",GIT_CONFIG_COUNT="1",GIT_CONFIG_KEY_0="core.hooksPath",GIT_CONFIG_VALUE_0="/dev/null")

# ---------- swift manifest as data ----------
def strip_comments(s, keep_strings=True):
    out=[];i=0;n=len(s)
    while i<n:
        c=s[i]
        if c=='"':
            if s.startswith('"""',i):
                j=s.find('"""',i+3); j=n if j<0 else j+3
            else:
                j=i+1
                while j<n and s[j]!='"':
                    j+= 2 if s[j]=='\\' else 1
                j+=1
            out.append(s[i:j]); i=j
        elif s.startswith("//",i):
            j=s.find("\n",i); i=n if j<0 else j
        elif s.startswith("/*",i):
            j=s.find("*/",i+2); i=n if j<0 else j+2
        else: out.append(c); i+=1
    return "".join(out)
def balanced(s,i):  # s[i] is an opener; return index of matching closer
    op=s[i]; cl={"(":")","[":"]","{":"}"}[op]; d=0;n=len(s);j=i
    while j<n:
        c=s[j]
        if c=='"':
            if s.startswith('"""',j):
                k=s.find('"""',j+3); j=n if k<0 else k+3; continue
            j+=1
            while j<n and s[j]!='"': j+= 2 if s[j]=='\\' else 1
            j+=1; continue
        if c in "([{": d+=1
        elif c in ")]}":
            d-=1
            if d==0: return j
        j+=1
    return n
def split_top(s):
    parts=[];d=0;cur=[];j=0;n=len(s)
    while j<n:
        c=s[j]
        if c=='"':
            k=j+1
            while k<n and s[k]!='"': k+= 2 if s[k]=='\\' else 1
            cur.append(s[j:k+1]); j=k+1; continue
        if c in "([{": d+=1
        elif c in ")]}": d-=1
        if c=="," and d==0: parts.append("".join(cur).strip()); cur=[]
        else: cur.append(c)
        j+=1
    if "".join(cur).strip(): parts.append("".join(cur).strip())
    return parts
def kwargs(s):
    d={}
    for p in split_top(s):
        m=re.match(r"^(\w+)\s*:\s*(.*)$",p,re.S)
        if m: d[m.group(1)]=m.group(2).strip()
    return d
def lits(s): return re.findall(r'"((?:[^"\\]|\\.)*)"',s or "")
def arr(v):
    if not v or not v.startswith("["): return []
    return split_top(v[1:balanced(v,0)])
def identity(url): return re.sub(r"\.git$","",url.rstrip("/")).split("/")[-1].split(":")[-1].lower()
def c99(n): return re.sub(r"[^0-9A-Za-z_]","_",n)

def parse_manifest(path):
    raw=open(path,errors="replace").read()
    tv=re.search(r"swift-tools-version\s*:\s*([0-9.]+)",raw)
    text=strip_comments(raw)
    flags=[]
    nostr=re.sub(r'"(?:[^"\\\n]|\\.)*"','""',text)
    for nm,rx in [("#if",r"#if\b"),("loop",r"\bfor\s+\w+\s+in\b"),("if/else",r"\bif\b|\belse\b|\bswitch\b"),("env",r"ProcessInfo|getenv|environment"),("fs",r"FileManager|contentsOf|fileExists"),("computed",r"\.(map|filter|flatMap|joined|reduce|compactMap)\b|\]\s*\+|\+\s*\["),("variables",r"^\s*(let|var)\s+(?!package\b)\w+")]:
        if re.search(rx,nostr,re.M): flags.append(nm)
    info={"tools":tv.group(1) if tv else None,"flags":flags,"targets":[],"products":{},"deps":[],"parsed":False}
    k=text.find("Package(")
    if k<0: return info
    inner=text[k+7+1:balanced(text,k+7)]
    top=kwargs(inner)
    info["name"]=(lits(top.get("name","")) or [None])[0]
    for e in arr(top.get("dependencies","")):
        m=re.match(r"^\.package\s*\((.*)\)$",e,re.S)
        if not m: info["flags"].append("nonliteral-dep");continue
        a=kwargs(m.group(1)); u=(lits(a.get("url","")) or [None])[0]; pth=(lits(a.get("path","")) or [None])[0]
        fr=(lits(a.get("from","")) or lits(a.get("exact","")) or [None])[0]
        if not fr:
            mm=re.search(r'"([\d.]+)"\s*\.\.[.<]',e); fr=mm.group(1) if mm else None
        if u: info["deps"].append({"url":u,"id":identity(u),"from":fr,"rev":(lits(a.get("revision","")) or [None])[0],"branch":(lits(a.get("branch","")) or [None])[0]})
        elif pth: info["deps"].append({"path":pth,"id":identity(pth)})
    for e in arr(top.get("products","")):
        m=re.match(r"^\.(library|executable)\s*\((.*)\)$",e,re.S)
        if m:
            a=kwargs(m.group(2)); nm=(lits(a.get("name","")) or [None])[0]
            if nm: info["products"][nm]=lits(a.get("targets",""))
    for e in arr(top.get("targets","")):
        m=re.match(r"^\.(\w+)\s*\((.*)\)$",e,re.S)
        if not m: info["flags"].append("nonliteral-target");continue
        kind=m.group(1);a=kwargs(m.group(2));nm=(lits(a.get("name","")) if re.match(r'^"',a.get("name","")) else [])
        if not nm: info["flags"].append("nonliteral-name");continue
        deps=[]
        for d in arr(a.get("dependencies","")):
            if re.match(r'^"',d): deps.append(("by",lits(d)[0],None))
            else:
                mm=re.match(r"^\.(\w+)\s*\((.*)\)$",d,re.S)
                if not mm: info["flags"].append("nonliteral-targetdep");continue
                da=kwargs(mm.group(2)); l=lits(da.get("name","")) or lits(mm.group(2))[:1]
                pk=(lits(da.get("package","")) or [None])[0]
                if mm.group(1)=="product": deps.append(("product",l[0],pk))
                elif l: deps.append(("by",l[0],None))
        ss=a.get("swiftSettings","")
        defs=[x for x in re.findall(r'\.define\(\s*"(\w+)"\s*\)',ss)]
        info["targets"].append({"kind":kind,"name":nm[0],"deps":deps,"path":(lits(a.get("path","")) or [None])[0],
          "sources":lits(a.get("sources","")) if "sources" in a else None,"exclude":lits(a.get("exclude","")),
          "hdr":(lits(a.get("publicHeadersPath","")) or [None])[0],"defines":defs,"unsafe":"unsafeFlags" in ss})
    info["parsed"]=bool(info["targets"])
    return info

# ---------- module discovery ----------
SKIPDIRS={".build",".git","Pods","Carthage","checkouts","DerivedData","node_modules","build",".swiftpm","Tests","UITests"}
def swift_files(d,excl=(),only=None):
    out=[];ex=[os.path.normpath(os.path.join(d,e)) for e in excl]
    for r,ds,fs in os.walk(d):
        ds[:]=[x for x in ds if x not in {".build",".git"} and not x.endswith(".xcodeproj")]
        for f in fs:
            p=os.path.join(r,f)
            if not f.endswith(".swift"): continue
            if any(p==e or p.startswith(e+os.sep) for e in ex): continue
            if only is not None and not any(os.path.normpath(p).startswith(os.path.normpath(os.path.join(d,o))) for o in only): continue
            out.append(p)
    return sorted(out)
def clang_files(d): 
    return [os.path.join(r,f) for r,_,fs in os.walk(d) for f in fs if re.search(r"\.(c|m|mm|cpp|cc)$",f)]
def target_dir(pkgdir,t,ntargets):
    if t["path"]: return os.path.join(pkgdir,t["path"])
    for base in ("Sources","Source","src","srcs"):
        p=os.path.join(pkgdir,base,t["name"])
        if os.path.isdir(p): return p
    if ntargets==1 and os.path.isdir(os.path.join(pkgdir,"Sources")): return os.path.join(pkgdir,"Sources")
    return None

# ---------- fetch ----------
def https(u):
    m=re.match(r"^git@([^:]+):(.*)$",u)
    return "https://%s/%s"%(m.group(1),m.group(2)) if m else u
def resolved_pins(paths):
    pins={}
    for p in paths:
        if not os.path.isfile(p): continue
        try: j=json.load(open(p))
        except Exception: continue
        lst=j.get("pins") or (j.get("object") or {}).get("pins") or []
        for x in lst:
            u=x.get("location") or x.get("repositoryURL"); st=x.get("state") or {}
            if u: pins[identity(u)]={"url":u,"rev":st.get("revision"),"ver":st.get("version")}
    return pins
def fetch(url,dest,rev=None,tag=None):
    os.makedirs(dest,exist_ok=True)
    url=https(url)
    run(["git","init","-q"],cwd=dest,env=GITENV); run(["git","remote","add","origin",url],cwd=dest,env=GITENV)
    ref=rev or ("refs/tags/"+tag if tag else "HEAD")
    rc,o,e,to,_=run(["git","fetch","-q","--depth","1","origin",ref],cwd=dest,timeout=180,env=GITENV)
    if rc!=0: return False,("timeout" if to else (e.strip().splitlines() or ["fetch failed"])[-1][:200])
    rc,o,e,_,_=run(["git","checkout","-q","FETCH_HEAD"],cwd=dest,env=GITENV)
    return rc==0,e[:200]
def pick_tag(url,frm):
    rc,o,e,_,_=run(["git","ls-remote","--tags",https(url)],timeout=60,env=GITENV)
    tags=[]
    for l in o.splitlines():
        m=re.search(r"refs/tags/v?(\d+)\.(\d+)\.(\d+)$",l)
        if m: tags.append((tuple(map(int,m.groups())),l.split("refs/tags/")[1]))
    if not tags: return None
    if frm:
        try: mj=int(frm.split(".")[0]); c=[t for t in tags if t[0][0]==mj] or tags
        except Exception: c=tags
    else: c=tags
    return max(c)[1]

# ---------- compile ----------
GEN={"R","L10n","Asset","Assets","Strings","Images","Fonts","Colors","ImageAsset","ColorAsset","Localizable","Sourcery"}
def classify_errors(err):
    res={"macro":0,"nomodule":{},"bundle_module":0,"generated":0,"other":0,"first":[]}
    files=set()
    for l in err.splitlines():
        m=re.match(r"^(.*?\.(?:swift|h)):\d+:\d+: error: (.*)$",l)
        if not m:
            m2=re.match(r"^error: (.*)$",l)
            if not m2: continue
            msg=m2.group(1); f=None
        else: f,msg=m.group(1),m.group(2)
        if f and f.endswith(".swift"): files.add(f)
        mm=re.search(r"no such module '([^']+)'",msg)
        if mm: res["nomodule"][mm.group(1)]=res["nomodule"].get(mm.group(1),0)+1
        elif re.search(r"macro|plugin",msg,re.I) : res["macro"]+=1
        elif re.search(r"Bundle.*module|has no member 'module'",msg): res["bundle_module"]+=1
        elif re.match(r"cannot find '(\w+)' in scope",msg) and re.match(r"cannot find '(\w+)' in scope",msg).group(1) in GEN: res["generated"]+=1
        else:
            res["other"]+=1
            if len(res["first"])<3: res["first"].append(msg[:160])
    res["files_with_errors"]=len(files)
    return res
def count_store(d):
    u=r=0
    for root,_,fs in os.walk(d):
        if root.endswith(os.sep+"units"): u+=len(fs)
        elif os.sep+"records"+os.sep in root+os.sep: r+=len(fs)
    return u,r

class Ctx: pass
def compile_graph(mods, out, sdkargs_fn, tlimit=1100):
    """mods: dict id -> {name,files,deps(list of ids),swiftver,defines,extra(list),clang(bool)}; topo order, fail-soft."""
    order=[];seen={};
    def visit(i):
        if seen.get(i): return
        seen[i]=1
        for d in mods[i]["deps"]:
            if d in mods: visit(d)
        order.append(i)
    for i in mods: visit(i)
    t0=time.time(); os.makedirs(out+"/mod",exist_ok=True)
    for i in order:
        m=mods[i]
        if m.get("clang") or m.get("skip"): continue
        if not m["files"]: m["status"]="no-swift-files"; continue
        if time.time()-t0>tlimit: m["status"]="tree-timeout"; continue
        cl=[];
        def clos(x,acc):
            for d in mods[x]["deps"]:
                if d in mods and d not in acc:
                    acc.add(d); clos(d,acc)
            return acc
        cset=clos(i,set())
        for d in cset:
            if mods[d].get("clang"): cl+=mods[d]["clangargs"]
        blocked=[d for d in mods[i]["deps"] if d in mods and mods[d].get("status") in ("tree-timeout","timeout","binary-artifact")]
        cmd=["swiftc","-emit-module","-emit-module-path","%s/mod/%s.swiftmodule"%(out,m["modname"]),"-module-name",m["modname"],
             "-I",out+"/mod","-index-store-path","%s/idx/%s"%(out,re.sub(r"\W","_",i)),"-index-ignore-system-modules",
             "-Xfrontend","-experimental-allow-module-with-compiler-errors","-D","SWIFT_PACKAGE"]+sdkargs_fn(m)
        if not any(os.path.basename(f)=="main.swift" for f in m["files"]): cmd.append("-parse-as-library")
        if m.get("swiftver"): cmd+=["-swift-version",m["swiftver"]]
        for dfn in m.get("defines",[]): cmd+=["-D",dfn]
        cmd+=cl+m.get("extra",[])+m["files"]
        rc,o,e,to,dt=run(cmd,timeout=240)
        m["rc"]=rc;m["secs"]=round(dt,1)
        if to: m["status"]="timeout"; continue
        ce=classify_errors(e); m["err"]=ce
        ne=ce["macro"]+ce["other"]+ce["bundle_module"]+ce["generated"]+sum(ce["nomodule"].values()); m["n_errors"]=ne
        m["status"]="clean" if (rc==0 and ne==0) else "errors"
        u,r=count_store(out+"/idx/"+re.sub(r"\W","_",i)); m["units"]=u;m["records"]=r
        m["files_with_errors"]=ce["files_with_errors"]
    return order

# ---------- SwiftPM graph ----------
class Pkgs:
    def __init__(self,work,rootdir,pins):
        self.work=work;self.pins=pins;self.pk={};self.fetchlog={};self.rootdir=rootdir
    def load(self,pid,pdir):
        mp=os.path.join(pdir,"Package.swift")
        if not os.path.isfile(mp): self.pk[pid]={"dir":pdir,"info":None}; return
        self.pk[pid]={"dir":pdir,"info":parse_manifest(mp)}
    def ensure(self,dep,parent_dir):
        pid=dep["id"]
        if pid in self.pk: return
        if "path" in dep:
            self.load(pid,os.path.normpath(os.path.join(parent_dir,dep["path"]))); self.fetchlog[pid]="local"; return
        pin=self.pins.get(pid); dest=os.path.join(self.work,"deps",pid)
        if pin and pin.get("rev"): ok,why=fetch(pin["url"],dest,rev=pin["rev"]); src="resolved"
        elif dep.get("rev"): ok,why=fetch(dep["url"],dest,rev=dep["rev"]); src="revision"
        else:
            tag=pick_tag(dep["url"],dep.get("from")); src="no-lockfile:tag=%s"%tag
            ok,why=fetch(dep["url"],dest,tag=tag) if tag else fetch(dep["url"],dest)
        self.fetchlog[pid]=src if ok else "FAIL:%s:%s"%(src,why)
        if ok: self.load(pid,dest)
        else: self.pk[pid]={"dir":None,"info":None}
    def closure(self,pid=None):
        pass
    def products(self,pid):
        i=self.pk.get(pid,{}).get("info"); return i["products"] if i else {}
    def target(self,pid,name):
        i=self.pk.get(pid,{}).get("info")
        if not i: return None
        return next((t for t in i["targets"] if t["name"]==name),None)

def resolve_dep(P,pid,dep):
    kind,name,pk=dep
    res=[]
    if kind=="product":
        cands=[pk.lower()] if pk else []
        cands=[c for c in cands if c in P.pk] or [x for x in P.pk if name in P.products(x)] or [x for x in P.pk if P.target(x,name)]
        for c in cands[:1]:
            tl=P.products(c).get(name) or ([name] if P.target(c,name) else [])
            res+=[(c,t) for t in tl]
        if not cands: res.append((None,name))
    else:
        if P.target(pid,name): res.append((pid,name))
        else:
            cands=[x for x in P.pk if name in P.products(x)]
            for c in cands[:1]: res+=[(c,t) for t in P.products(c)[name]]
            if not cands:
                cands=[x for x in P.pk if P.target(x,name)]
                res+=[(c,name) for c in cands[:1]]
            if not cands: res.append((None,name))
    return res

def build_pkg_mods(P,rootid,roots):
    """roots: list of (pid,targetname) needed. returns mods dict, macros_seen, unresolved"""
    mods={};macros=set();unres=[];stack=list(roots)
    while stack:
        pid,tn=stack.pop(); key="%s/%s"%(pid,tn)
        if key in mods: continue
        t=P.target(pid,tn)
        if t is None: mods[key]={"name":tn,"pkg":pid,"files":[],"deps":[],"status":"unresolved-target","root":pid==rootid};unres.append(key);continue
        d=P.pk[pid]["dir"];info=P.pk[pid]["info"]
        m={"name":tn,"pkg":pid,"kind":t["kind"],"deps":[],"files":[],"root":pid==rootid,"modname":c99(tn),"defines":t["defines"]}
        mods[key]=m
        if t["kind"]=="macro": m["skip"]=True; m["status"]="macro-implementation(not typed)"; macros.add(key); continue
        if t["kind"]=="plugin": m["skip"]=True; m["status"]="plugin(not typed)"; continue
        if t["kind"]=="binaryTarget": m["skip"]=True; m["status"]="binary-artifact"; continue
        tdir=target_dir(d,t,len([x for x in info["targets"] if x["kind"] not in("testTarget",)]))
        if tdir and os.path.isdir(tdir):
            sw=swift_files(tdir,t["exclude"],t["sources"])
            m["files"]=sw
            if not sw and clang_files(tdir):
                m["clang"]=True; inc=os.path.join(tdir,t["hdr"] or "include")
                mm=os.path.join(P.work,"modulemaps",c99(key),"module.modulemap"); os.makedirs(os.path.dirname(mm),exist_ok=True)
                hdr=os.path.join(inc,tn+".h")
                open(mm,"w").write('module %s {\n %s\n export *\n}\n'%(c99(tn),'umbrella header "%s"'%hdr if os.path.isfile(hdr) else 'umbrella "%s"'%inc))
                m["clangargs"]=["-Xcc","-fmodule-map-file="+mm,"-Xcc","-I"+inc]
            if t["kind"]=="systemLibrary":
                mm=os.path.join(tdir,"module.modulemap"); m["clang"]=True; m["clangargs"]=["-Xcc","-fmodule-map-file="+mm] if os.path.isfile(mm) else []
        else: m["status"]="no-source-dir"
        if t["kind"]=="systemLibrary" and "clang" not in m: m["clang"]=True;m["clangargs"]=[]
        tv=(info.get("tools") or "5").split(".")[0]
        m["swiftver"]="5" if int(tv or 5)<6 else None
        m["extra"]=["-package-name",pid]
        for dep in t["deps"]:
            for (cp,ct) in resolve_dep(P,pid,dep):
                if cp is None: m.setdefault("missing_deps",[]).append(ct); continue
                k2="%s/%s"%(cp,ct); m["deps"].append(k2)
                if P.target(cp,ct) and P.target(cp,ct)["kind"]=="macro": macros.add(k2); m.setdefault("macro_deps",[]).append(k2)
                else: stack.append((cp,ct))
    return mods,macros,unres

def sdk_mac(m): return ["-sdk",MACSDK] if MACSDK else []
MACSDK=None
def tier_z_pkg(root,work,mac=True):
    global MACSDK
    if mac: MACSDK=run(["xcrun","--show-sdk-path"])[1].strip()
    mp=os.path.join(root,"Package.swift"); r={"tier":"Z","kind":"package"}
    if not os.path.isfile(mp): r["error"]="no Package.swift"; return r
    info=parse_manifest(mp); r["manifest"]={k:info[k] for k in ("tools","flags","parsed")}; r["manifest"]["declarative"]=(not info["flags"]) and info["parsed"]
    r["manifest"]["n_targets"]=len(info["targets"])
    pins=resolved_pins([root+"/Package.resolved",root+"/.package.resolved"]); r["lockfile"]=bool(pins)
    P=Pkgs(work,root,pins); rid=identity(os.path.basename(root)) or "root"; P.load("root",root)
    # discover needed packages transitively (BFS over manifests)
    q=[("root",root)];seen=set()
    while q:
        pid,pd=q.pop(0)
        if pid in seen: continue
        seen.add(pid); inf=P.pk[pid]["info"] if pid in P.pk else None
        if not inf: continue
        for dep in inf["deps"]:
            P.ensure(dep,pd)
            if P.pk.get(dep["id"],{}).get("dir"): q.append((dep["id"],P.pk[dep["id"]]["dir"]))
        if len(P.pk)>80: r["dep_cap"]=True;break
    r["deps"]={"declared_total":len(P.pk)-1,"fetched":sum(1 for k,v in P.fetchlog.items() if not v.startswith("FAIL")),"log":P.fetchlog,"unreadable_manifests":sorted(k for k,v in P.pk.items() if k!="root" and v.get("dir") and not (v["info"] and v["info"]["parsed"])),"nondeclarative_manifests":sorted(k for k,v in P.pk.items() if k!="root" and v.get("info") and v["info"]["flags"])}
    roots=[("root",t["name"]) for t in info["targets"] if t["kind"] in("target","executableTarget","systemLibrary","macro")]
    # library targets only needed by transitive closure from roots; roots are the package's own
    mods,macros,unres=build_pkg_mods(P,"root",roots)
    for k,m in mods.items(): m["root"]=m["pkg"]=="root"
    compile_graph(mods,os.path.join(work,"out"),sdk_mac)
    r["modules"]=summarise(mods,macros)
    return r
def summarise(mods,macros):
    out=[]
    for k,m in mods.items():
        e=m.get("err") or {}
        out.append({"id":k,"root":m.get("root"),"kind":m.get("kind"),"files":len(m.get("files",[])),"status":m.get("status"),
          "files_with_errors":m.get("files_with_errors"),"n_errors":m.get("n_errors"),"units":m.get("units"),"records":m.get("records"),"secs":m.get("secs"),
          "macro_deps":m.get("macro_deps"),"missing_deps":m.get("missing_deps"),
          "err":{kk:vv for kk,vv in e.items() if kk!="files_with_errors"}} )
    return out

# ---------- tier 0: manifest-less ----------
def tier0(root,work,mac=True):
    global MACSDK
    if mac and not MACSDK: MACSDK=run(["xcrun","--show-sdk-path"])[1].strip()
    groups={}
    for f in swift_files(root):
        rel=os.path.relpath(f,root).split(os.sep)
        if any(x in SKIPDIRS or x.endswith(".xcodeproj") or x.endswith(".xcworkspace") for x in rel[:-1]) : continue
        key=rel[1] if rel[0] in("Sources","Source","src") and len(rel)>2 else (rel[0] if len(rel)>1 else "_root")
        groups.setdefault(key,[]).append(f)
    mods={"t0/"+k:{"name":k,"modname":c99(k),"files":v,"deps":[],"extra":[]} for k,v in groups.items()}
    compile_graph(mods,os.path.join(work,"out0"),sdk_mac,tlimit=600)
    return {"tier":"0","modules":summarise(mods,set())}

# ---------- Xcode project as data ----------
def load_pbx(path):
    rc,o,e,_,_=run(["plutil","-convert","json","-o","-",path],timeout=60)
    if rc!=0: return None
    return json.loads(o)
def pbx_modules(proj_dir_of_xcodeproj,pbxpath,work,P,flags):
    """Returns app modules dict (ids 'app/<proj>/<target>') using pbx data; P is the Pkgs used for SwiftPM deps."""
    j=load_pbx(pbxpath)
    if not j: return None,None
    O=j["objects"]; root=O[j["rootObject"]]; pdir=os.path.dirname(proj_dir_of_xcodeproj)
    pdir=os.path.normpath(os.path.join(pdir,root.get("projectDirPath","") or ""))
    parent={}
    for oid,o in O.items():
        if o.get("isa") in("PBXGroup","PBXVariantGroup","PBXFileSystemSynchronizedRootGroup","XCVersionGroup"):
            for c in o.get("children",[]): parent[c]=oid
    for oid,o in O.items():
        if o.get("isa")=="PBXProject":
            parent[o["mainGroup"]]=None
    memo={}
    def gpath(oid):
        if oid in memo: return memo[oid]
        o=O.get(oid) or {}; p=o.get("path"); st=o.get("sourceTree","<group>")
        if st=="SOURCE_ROOT": base=pdir
        elif st=="<absolute>": base=""
        elif st=="<group>":
            par=parent.get(oid); base=gpath(par) if par else pdir
        else: base=None
        r=None if base is None else (os.path.normpath(os.path.join(base,p)) if p else base)
        memo[oid]=r; return r
    def settings(cl,debug=True):
        s={}
        cfgs=(O.get(cl) or {}).get("buildConfigurations",[])
        for c in cfgs:
            if (O[c].get("name")=="Debug") or (not s and c==cfgs[0]):
                s=dict(O[c].get("buildSettings",{}))
                if O[c].get("name")=="Debug": break
        return s
    pset=settings(root.get("buildConfigurationList"))
    mods={};byid={};prodref={}
    for tid in root.get("targets",[]):
        t=O[tid]
        if t.get("isa")!="PBXNativeTarget": continue
        pt=t.get("productType","")
        if "test" in pt or "ui-testing" in pt: continue
        if "bundle" in pt and "app-extension" not in pt and "framework" not in pt and "application" not in pt and "library" not in pt and "tool" not in pt: continue
        byid[tid]=t;prodref[t.get("productReference")]=tid
    P2={}
    for tid,t in byid.items():
        s=dict(pset); s.update(settings(t.get("buildConfigurationList")))
        files=[];missing=0;objc=0
        def addfile(p):
            nonlocal missing,objc
            if p is None: return
            if p.endswith(".swift"):
                if os.path.isfile(p): files.append(p)
                else: missing+=1
            elif re.search(r"\.(m|mm|c|cpp)$",p): objc+=1
        for ph in t.get("buildPhases",[]):
            po=O[ph]
            if po.get("isa")=="PBXSourcesBuildPhase":
                for bf in po.get("files",[]):
                    fr=(O.get(bf) or {}).get("fileRef")
                    if not fr: continue
                    fo=O.get(fr,{})
                    if fo.get("isa") in("PBXVariantGroup",): continue
                    addfile(gpath(fr))
        for sg in t.get("fileSystemSynchronizedGroups",[]) or []:
            g=O.get(sg,{}); base=gpath(sg)
            exc=set()
            for ex in g.get("exceptions",[]) or []:
                eo=O.get(ex,{})
                if eo.get("target")==tid: exc|=set(eo.get("membershipExceptions",[]))
            if base and os.path.isdir(base):
                for f in swift_files(base):
                    if os.path.relpath(f,base) not in exc: files.append(f)
        name=t["name"]
        mn=s.get("PRODUCT_MODULE_NAME") or s.get("PRODUCT_NAME") or name
        if "$" in mn: mn=name
        sdk=(s.get("SDKROOT") or "iphoneos"); sp=str(s.get("SUPPORTED_PLATFORMS",""))
        if sdk=="auto": sdk="macosx" if (sp.startswith("macosx") or "iphone" not in sp and "macosx" in sp) else "iphoneos"
        dep=[]
        for d in t.get("dependencies",[]):
            tt=(O.get(d) or {}).get("target")
            if tt in byid: dep.append("app/%s"%O[tt]["name"])
        for ph in t.get("buildPhases",[]):
            po=O[ph]
            if po.get("isa")=="PBXFrameworksBuildPhase":
                for bf in po.get("files",[]):
                    fr=(O.get(bf) or {}).get("fileRef")
                    if fr in prodref: dep.append("app/%s"%O[prodref[fr]]["name"])
        spm=[]
        for pd in t.get("packageProductDependencies",[]) or []:
            po=O.get(pd,{}); pk=O.get(po.get("package"),{}) if po.get("package") else None
            spm.append((po.get("productName"),pk))
        defines=[x for x in str(s.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS","")).split() if re.match(r"^\w+$",x)]
        mods["app/"+name]={"name":name,"modname":c99(mn),"files":files,"deps":dep,"kind":pt.split(".")[-1],"root":True,"defines":defines,
            "sdk":sdk,"target":s.get("IPHONEOS_DEPLOYMENT_TARGET") or s.get("MACOSX_DEPLOYMENT_TARGET") or s.get("TVOS_DEPLOYMENT_TARGET") or s.get("WATCHOS_DEPLOYMENT_TARGET"),
            "swiftver":(re.match(r"^(\d+)",str(s.get("SWIFT_VERSION",""))) or [None,None])[1] if s.get("SWIFT_VERSION") else None,
            "missing_src":missing,"objc_files":objc,"extra":[],"spm":spm,"bridging":s.get("SWIFT_OBJC_BRIDGING_HEADER")}
        if mods["app/"+name]["bridging"]:
            b=os.path.normpath(os.path.join(pdir,mods["app/"+name]["bridging"].replace("$(SRCROOT)","").replace("$(PROJECT_DIR)","").lstrip("/")))
            if os.path.isfile(b): mods["app/"+name]["extra"]=["-import-objc-header",b]
            else: mods["app/"+name]["bridge_missing"]=True
    pkgrefs={}
    for oid,o in O.items():
        if o.get("isa")=="XCRemoteSwiftPackageReference": pkgrefs[oid]={"url":o.get("repositoryURL"),"req":o.get("requirement",{})}
        if o.get("isa")=="XCLocalSwiftPackageReference": pkgrefs[oid]={"path":o.get("relativePath")}
    return mods,{"pdir":pdir,"pkgrefs":pkgrefs,"O":O}

def sdk_for(m):
    sdk=m.get("sdk","iphoneos"); dt=m.get("target")
    name={"iphoneos":"iphonesimulator","appletvos":"appletvsimulator","watchos":"watchsimulator","xros":"xrsimulator","macosx":"macosx"}.get(sdk,sdk)
    if name not in SDKS:
        SDKS[name]=run(["xcrun","--sdk",name,"--show-sdk-path"])[1].strip()
    a=["-sdk",SDKS[name]] if SDKS[name] else []
    tri={"iphonesimulator":"arm64-apple-ios%s-simulator"%(dt or "15.0"),"macosx":"arm64-apple-macos%s"%(dt or "12.0"),"appletvsimulator":"arm64-apple-tvos%s-simulator"%(dt or "15.0"),"watchsimulator":"arm64-apple-watchos%s-simulator"%(dt or "8.0"),"xrsimulator":"arm64-apple-xros%s-simulator"%(dt or "1.0")}.get(name)
    if tri: a+=["-target",tri]
    return a
SDKS={}

def find_containers(root):
    out=[]
    for r,ds,fs in os.walk(root):
        rel=os.path.relpath(r,root)
        if rel.count(os.sep)>=4: ds[:]=[]; continue
        ds[:]=[d for d in ds if d not in{".git","Pods","Carthage","node_modules",".build"} and not d.endswith(".xcodeproj") and not d.endswith(".xcworkspace")] + [d for d in ds if d.endswith(".xcodeproj") or d.endswith(".xcworkspace")]
        for d in list(ds):
            if d.endswith(".xcodeproj"): out.append(os.path.join(r,d))
            if d.endswith(".xcodeproj") or d.endswith(".xcworkspace"): ds.remove(d)
    return out

def tier_z_app(root,work):
    r={"tier":"Z","kind":"app"}
    projs=[p for p in find_containers(root) if "/Pods/" not in p and "/Carthage/" not in p and not p.endswith("Pods.xcodeproj")]
    r["xcodeprojs"]=[os.path.relpath(p,root) for p in projs]
    r["features"]={"podfile":os.path.exists(root+"/Podfile"),"pods_dir":os.path.isdir(root+"/Pods"),"cartfile":os.path.exists(root+"/Cartfile"),
                   "xcodegen":bool(glob.glob(root+"/**/project.yml",recursive=True)),"tuist":bool(glob.glob(root+"/**/Project.swift",recursive=True))}
    if not projs: r["error"]="no xcodeproj"; return r
    pins=resolved_pins(glob.glob(root+"/**/Package.resolved",recursive=True)[:10]); r["lockfile"]=bool(pins)
    P=Pkgs(work,root,pins); allmods={};ctxs=[]
    for k,pj in enumerate(projs[:4]):
        mods,ctx=pbx_modules(pj,pj+"/project.pbxproj",work,P,None)
        if mods is None: r.setdefault("pbx_unreadable",[]).append(os.path.relpath(pj,root)); continue
        for kk,m in mods.items():
            allmods["%d:%s"%(k,kk)]=m; m["_p"]=k
        ctxs.append((k,mods,ctx))
    # remap intra-project deps with prefix
    for k,mods,ctx in ctxs:
        for kk,m in mods.items():
            m["deps"]=["%d:%s"%(k,d) for d in m["deps"]]
    # SwiftPM deps
    need=[]
    for k,mods,ctx in ctxs:
        for kk,m in mods.items():
            for (prod,ref) in m["spm"]:
                if not ref: continue
                if ref.get("relativePath"): dep={"id":identity(ref["relativePath"]),"path":os.path.join(ctx["pdir"],ref["relativePath"])}
                elif ref.get("repositoryURL"):
                    req=ref.get("requirement",{}); dep={"url":ref["repositoryURL"],"id":identity(ref["repositoryURL"]),"from":req.get("minimumVersion") or req.get("version"),"rev":req.get("revision"),"branch":req.get("branch")}
                else: continue
                P.ensure(dep,ctx["pdir"])
                m.setdefault("spm_resolved",[]).append((dep["id"],prod))
    # transitively fetch manifests' deps
    q=[x for x in list(P.pk)];seen=set()
    while q:
        pid=q.pop(0)
        if pid in seen: continue
        seen.add(pid); inf=P.pk[pid]["info"]
        if not inf or not P.pk[pid]["dir"]: continue
        for dep in inf["deps"]:
            P.ensure(dep,P.pk[pid]["dir"]); q.append(dep["id"])
        if len(P.pk)>100: r["dep_cap"]=True;break
    roots=[]
    for k,mods,ctx in ctxs:
        for kk,m in mods.items():
            for (pid,prod) in m.get("spm_resolved",[]):
                for (cp,ct) in resolve_dep(P,"-",("product",prod,pid)):
                    if cp is None: m.setdefault("missing_deps",[]).append(ct); continue
                    roots.append((cp,ct)); m["deps"].append("%s/%s"%(cp,ct))
                    if P.target(cp,ct) and P.target(cp,ct)["kind"]=="macro": m.setdefault("macro_deps",[]).append("%s/%s"%(cp,ct))
    pm,macros,unres=build_pkg_mods(P,"-",roots)
    for kk,m in pm.items(): m["root"]=False; m["sdkforpkg"]=True
    allmods.update(pm)
    r["deps"]={"fetched":sum(1 for v in P.fetchlog.values() if not v.startswith("FAIL")),"declared_total":len(P.fetchlog),"log":P.fetchlog,"unreadable_manifests":sorted(k for k,v in P.pk.items() if v.get("dir") and not (v["info"] and v["info"]["parsed"])),"nondeclarative_manifests":sorted(k for k,v in P.pk.items() if v.get("info") and v["info"]["flags"])}
    for kk,m in allmods.items():
        if "sdk" not in m: m["sdk"]="iphoneos"; m["target"]="15.0"
    r["app_missing_sources"]=sum(m.get("missing_src",0) for m in allmods.values())
    r["app_objc_files"]=sum(m.get("objc_files",0) for m in allmods.values())
    compile_graph(allmods,os.path.join(work,"out"),sdk_for)
    r["modules"]=summarise(allmods,macros)
    for s,(kk,m) in zip(r["modules"],allmods.items()):
        s["missing_src"]=m.get("missing_src");s["bridge_missing"]=m.get("bridge_missing")
    return r
