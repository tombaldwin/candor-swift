import Foundation
func run(_ name: String, _ f: () -> Void) { f() }
_ = true.litCallerLoud; _ = true.litCallerTwin
_ = kpCallerDyn([KPLoud()]); _ = kpCallerConc([KPBox()]); _ = kpTwinConc([KPBoxQ()]); _ = KPOwner().ownerDesc
let ev = PBEv.a(PBPayload()); _ = ev.evDesc; _ = ev.description; _ = ev.evExpanded; _ = ev.errorDescription; _ = ev.evIfCase
_ = PBEvQ.a(PBQuiet()).evQDesc
_ = SubAlias()[dynamicMember: \SubCompSet.one]; _ = SubQAlias()[dynamicMember: \SubCompSet.one]
_ = SICold(n: 1); _ = SIHot(n: 1)
let oc = ObsC<Int>(); _ = PSeq(raw: oc).subscribe(on: 1)
let oq = ObsCQ<Int>(); _ = PSeqQ(source: oq).subscribeQ(on: 1)
NMgr().fulfill((NProm(), NSError(domain: "x", code: 1))); NMgr().fulfill((NProm(), nil))
NMgr2().fulfill2((NProm2(), NSError(domain: "x", code: 1)))
var dp = DParser(delegate: DLoud()); dp.feed([1])
var o: FProm? = FProm(); o.setOrCascade(to: FProm())
var o2: FProm2? = FProm2(); o2.setOrCascade2(to: FProm2())
