#!/usr/bin/env python3
"""census.py <owner/repo> <package|app> <outfile.json> <mac|linux>   (run ONLY on an ephemeral runner)"""
import json, os, re, subprocess, sys, time, glob, shutil, platform
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import zexec as Z
repo,kind,outf,plat=sys.argv[1:5]
W=os.path.join(os.environ.get("RUNNER_TEMP","/tmp"),"census-"+re.sub(r"\W","_",repo)); shutil.rmtree(W,ignore_errors=True); os.makedirs(W)
R={"repo":repo,"kind":kind,"platform":plat,"started":time.strftime("%FT%TZ",time.gmtime())}
src=os.path.join(W,"src"); T0=time.time()
rc,o,e,to,dt=Z.run(["git","clone","-q","--depth","1","--recurse-submodules","--shallow-submodules","https://github.com/%s.git"%repo,src],timeout=300,env=Z.GITENV)
R["clone"]={"rc":rc,"secs":round(dt,1),"err":e[-200:]}
def dump():
    json.dump(R,open(outf,"w"),indent=1)
if rc!=0 or not os.path.isdir(src): R["fatal"]="clone failed"; dump(); sys.exit(0)
R["sha"]=Z.run(["git","rev-parse","HEAD"],cwd=src)[1].strip()
R["toolchain"]=Z.run(["swift","--version"])[1].strip().splitlines()[0:1]
if plat=="mac": R["xcode"]=Z.run(["xcodebuild","-version"])[1].strip().replace("\n"," ")
allsw=Z.swift_files(src); R["swift_files_all"]=len(allsw)
# --- static consent features (data only)
F={}
mp=src+"/Package.swift"
if os.path.isfile(mp):
    t=Z.strip_comments(open(mp,errors="replace").read())
    F["manifest_plugin_decl"]=bool(re.search(r"\.plugin\(|plugins\s*:",t)); F["manifest_macro_decl"]=".macro(" in t
    F["swift_syntax_dep"]="swift-syntax" in t
pins=Z.resolved_pins(glob.glob(src+"/**/Package.resolved",recursive=True)[:10])
F["swift_syntax_pinned"]="swift-syntax" in pins; F["n_pins"]=len(pins)
pbxs=[p for p in glob.glob(src+"/**/project.pbxproj",recursive=True) if "/Pods/" not in p and "/Carthage/" not in p][:4]
sh=sb=0
for p in pbxs:
    j=Z.load_pbx(p)
    if not j: continue
    for o_ in j["objects"].values():
        if o_.get("isa")=="PBXShellScriptBuildPhase": sh+=1
        if o_.get("isa")=="XCBuildConfiguration" and str(o_.get("buildSettings",{}).get("ENABLE_USER_SCRIPT_SANDBOXING"))=="YES": sb+=1
F["run_script_phases"]=sh; F["user_script_sandboxing_YES_configs"]=sb
R["features"]=F; dump()
# --- tier 0 and tier Z (compiler only)
mac=plat=="mac"
try: R["tier0"]=Z.tier0(src,os.path.join(W,"t0"),mac)
except Exception as ex: R["tier0"]={"error":repr(ex)}
dump()
try:
    R["tierZ"]=Z.tier_z_pkg(src,os.path.join(W,"z"),mac) if kind=="package" else Z.tier_z_app(src,os.path.join(W,"z"))
except Exception as ex:
    import traceback; R["tierZ"]={"error":repr(ex),"tb":traceback.format_exc()[-800:]}
dump()
# --- build tier (EXECUTES tree code: manifest/plugins/macros/scripts) ---
REASONS=[("consent-macro-or-plugin",r"must be enabled before it can be used|is not trusted|Validate plug-in|Validate macro|macro .* must be enabled"),
 ("dependency-resolution",r"could not resolve|Failed to resolve|Could not resolve package|Failed to clone|repository .* not found|authentication failed|Could not fetch|dependency.*could not be resolved|Failed to fetch"),
 ("toolchain-or-sdk",r"swift-tools-version|requires.*newer|is not available in|Unable to find a destination|not installed|deployment target|unsupported|Swift Language Version|requires macOS|requires iOS|only available in"),
 ("missing-secret-or-config",r"GoogleService-Info|\.xcconfig|Secrets|Config\.|\.plist.*(not found|No such)|API.?KEY|No such file or directory.*(plist|json|env)"),
 ("manual-setup-pods-carthage",r"Pods-|Pods/|Carthage/|Podfile|pod install"),
 ("platform-framework-missing",r"no such module '(Combine|UIKit|AppKit|SwiftUI|Cocoa|CoreData|CoreLocation|Security|OSLog|CryptoKit|Network|WebKit|StoreKit|MapKit|AVFoundation|AVKit|CoreGraphics|QuartzCore|Metal|MetalKit|SpriteKit|SceneKit|ARKit|HealthKit|EventKit|Contacts|UserNotifications|CoreImage|CoreText|CoreMotion|CoreBluetooth|Photos|PhotosUI|GameKit|Accelerate|Darwin|os|XCTest)'"),
 ("compile-error",r"error: ")]
def reason(log,timed):
    if timed: return "timeout"
    for n,rx in REASONS:
        if re.search(rx,log,re.I): return n
    return "unknown"
def find_store(root):
    res=[]
    for r_,ds,fs in os.walk(root):
        if r_.endswith("v5/units") or r_.endswith("/units") and os.path.basename(os.path.dirname(r_))=="v5":
            res.append(os.path.relpath(os.path.dirname(os.path.dirname(r_)),root)); ds[:]=[]
    return res
def rootmods():
    z=R.get("tierZ") or {}
    return [m["id"].split("/",1)[1] for m in z.get("modules",[]) if m.get("root") and m.get("kind") not in("macro","plugin")]
B={}
if os.environ.get('CENSUS_NOBUILD'): B['skipped']='CENSUS_NOBUILD (local Z-only test)'
elif kind=="package" and os.path.isfile(mp):
    S=os.path.join(W,"scratch")
    rc,o,e,to,dt=Z.run(["swift","package","resolve"],cwd=src,timeout=420); B["resolve"]={"rc":rc,"secs":round(dt,1),"timeout":to,"tail":(o+e)[-300:]}
    rc,o,e,to,dt=Z.run(["swift","build","-c","debug","--scratch-path",S],cwd=src,timeout=1200)
    log=o+e; B["build"]={"rc":rc,"secs":round(dt,1),"timeout":to,"reason":None if rc==0 else reason(log,to),"errors":len(re.findall(r"error:",log)),"first_errors":[l[:220] for l in log.splitlines() if "error:" in l][:8],"tail":log[-600:]}
    B["store_dirs"]=find_store(S)
    st=[os.path.join(S,s) for s in B["store_dirs"]]; B["store_units"]=[Z.count_store(s) for s in st]
    mods={}
    for m in rootmods():
        c=Z.c99(m); found=bool(glob.glob(S+"/**/%s.swiftmodule"%c,recursive=True)) or bool(glob.glob(S+"/**/%s.build/*.o"%c,recursive=True))
        er=len(re.findall(r"/%s/[^\n]*error:"%re.escape(m),log))
        mods[m]={"built":found,"error_lines":er}
    B["modules"]=mods
    # third-party macro / plugin execution actually present in the checkouts
    ck=glob.glob(S+"/checkouts/*/Package.swift")+glob.glob(src+"/.build/checkouts/*/Package.swift")
    B["checkout_macros"]=sorted({os.path.basename(os.path.dirname(c)) for c in ck if ".macro(" in open(c,errors="replace").read()})
    B["checkout_plugins"]=sorted({os.path.basename(os.path.dirname(c)) for c in ck if re.search(r"\.plugin\(",open(c,errors="replace").read())})
    B["sandbox"]="macOS sandbox for manifest/plugins/macros" if mac else "none (Linux: unsandboxed)"
elif kind=="app" and mac:
    conts=[p for p in glob.glob(src+"/*.xcworkspace")+glob.glob(src+"/*/*.xcworkspace") if "xcodeproj" not in p and "/Pods/" not in p]
    projs=[p for p in Z.find_containers(src) if "/Pods/" not in p and "/Carthage/" not in p and not p.endswith("Pods.xcodeproj")]
    cont=("-workspace",conts[0]) if conts else (("-project",projs[0]) if projs else None)
    B["container"]=[cont[0],os.path.relpath(cont[1],src)] if cont else None
    if cont:
        rc,o,e,to,dt=Z.run(["xcodebuild","-list","-json"]+list(cont),cwd=os.path.dirname(cont[1]),timeout=600)
        sch=[]
        try: j=json.loads(o); sch=(j.get("workspace") or j.get("project") or {}).get("schemes",[])
        except Exception: pass
        B["list"]={"rc":rc,"schemes":sch[:15],"secs":round(dt,1),"err":e[-200:]}
        sch=[s for s in sch if not re.search(r"test|pods|mock",s,re.I)] or sch
        base=os.path.basename(repo).lower(); pick=next((s for s in sch if s.lower()==base),None) or next((s for s in sch if base in s.lower()),None) or (sch[0] if sch else None)
        B["scheme"]=pick
        if pick:
            zm=(R.get("tierZ") or {}).get("modules",[])
            dest="generic/platform=iOS Simulator"
            rcs,os_,es,_,_=Z.run(["xcodebuild","-showBuildSettings","-scheme",pick,"-json",cont[0],cont[1]],cwd=os.path.dirname(cont[1]),timeout=300)
            try:
                bs=[x["buildSettings"] for x in json.loads(os_) if x.get("buildSettings")]
                apps=[b for b in bs if "application" in str(b.get("PRODUCT_TYPE",""))] or bs
                sp=str(apps[0].get("SUPPORTED_PLATFORMS","")) if apps else ""
                B["supported_platforms"]=sp
                if "iphonesimulator" in sp or not sp: dest="generic/platform=iOS Simulator"
                elif "macosx" in sp: dest="generic/platform=macOS"
                elif "appletvsimulator" in sp: dest="generic/platform=tvOS Simulator"
                elif "watchsimulator" in sp: dest="generic/platform=watchOS Simulator"
                elif "xrsimulator" in sp: dest="generic/platform=visionOS Simulator"
            except Exception: B["supported_platforms"]="unreadable"
            B["destination"]=dest
            D=os.path.join(W,"dd")
            def xb(extra):
                return Z.run(["xcodebuild","build",cont[0],cont[1],"-scheme",pick,"-destination",dest,"-derivedDataPath",D,"CODE_SIGNING_ALLOWED=NO","COMPILER_INDEX_STORE_ENABLE=YES","ONLY_ACTIVE_ARCH=YES"]+extra,cwd=os.path.dirname(cont[1]),timeout=1500)
            rc,o,e,to,dt=xb([]); log=o+e
            B["build"]={"rc":rc,"secs":round(dt,1),"timeout":to,"reason":None if rc==0 else reason(log,to),"errors":len(re.findall(r"error:",log)),"first_errors":[l[:220] for l in log.splitlines() if "error:" in l][:8],"tail":log[-700:]}
            if rc!=0 and re.search(REASONS[0][1],log):
                shutil.rmtree(D,ignore_errors=True)
                rc,o,e,to,dt=xb(["-skipMacroValidation","-skipPackagePluginValidation"]); log=o+e
                B["build_with_consent_flags"]={"rc":rc,"secs":round(dt,1),"timeout":to,"reason":None if rc==0 else reason(log,to),"errors":len(re.findall(r"error:",log)),"first_errors":[l[:220] for l in log.splitlines() if "error:" in l][:8],"tail":log[-700:]}
            B["store_dirs"]=find_store(D)
            B["store_units"]=[Z.count_store(os.path.join(D,s)) for s in B["store_dirs"]]
            B["built_targets"]=sorted({os.path.basename(p)[:-6] for p in glob.glob(D+"/Build/Intermediates.noindex/**/*.build",recursive=True)})[:80]
            B["failed_targets"]=sorted(set(re.findall(r"\(in target '([^']+)'",log)))[:40]
            B["sandbox"]="Run Script phases: user script sandboxing only where ENABLE_USER_SCRIPT_SANDBOXING=YES (see features)"
elif kind=="app": B["skipped"]="app on linux: refused by construction (no Apple SDK)"
R["build"]=B; R["total_secs"]=round(time.time()-T0,1); R["finished"]=time.strftime("%FT%TZ",time.gmtime()); dump()
shutil.rmtree(W,ignore_errors=True)
