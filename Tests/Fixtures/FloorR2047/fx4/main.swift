import Foundation
let p = X4Parser(); p.delegate = X4Loud(); p.x4body([1])
let p2 = X4Parser2(); p2.delegate = X4Loud(); p2.x4body2([1])
let p3 = X4Parser3(d: X4Loud()); p3.x4body3([1])
let p4 = X4Parser4(); p4.delegate = X4Loud(); p4.x4body4([1])
let q = X4ParserQ(); q.delegate = X4Quiet(); q.x4bodyQ([1])
_ = X4Err.request(.a).x4errDesc; _ = X5Err.request(.a).x5outer; _ = X5Err.request(.a).x5desc
_ = X4Alias()[dynamicMember: \X4Comps.one]; _ = X4Alias2().viaMethod(); _ = X4Alias3().viaKP(); _ = X4Alias4()[dynamicMember: \X4Comps.one]
let o = X4O<Int>(); _ = X4PS(source: o).x4sub(on: X4Sch()); _ = X4PS2(source: o).x4other(on: X4Sch()); _ = X4PS3(source: o).x4third(on: X4Sch())
