import Foundation
// Z1: labeled associated value
enum Z1Err { enum R { case a }; case request(reason: R) }
extension Z1Err.R { var z1desc: String? { mark("Z1_callee"); return "r" } }
extension Z1Err { var z1outer: String? { switch self { case .request(let reason): return reason.z1desc } } }
// Z2: unlabeled twin of Z1, payload prop in qualified extension
enum Z2Err { enum R { case a }; case request(R) }
extension Z2Err.R { var z2desc: String? { mark("Z2_callee"); return "r" } }
extension Z2Err { var z2outer: String? { switch self { case .request(let reason): return reason.z2desc } } }
// Z3: labeled, property declared in the enum body
enum Z3Err { enum R { case a; var z3desc: String? { mark("Z3_callee"); return "r" } }; case request(reason: R) }
extension Z3Err { var z3outer: String? { switch self { case .request(let reason): return reason.z3desc } } }
// Z4: labeled, binding with label in pattern
enum Z4Err { enum R { case a }; case request(reason: R) }
extension Z4Err.R { var z4desc: String? { mark("Z4_callee"); return "r" } }
extension Z4Err { var z4outer: String? { switch self { case .request(reason: let reason): return reason.z4desc } } }
// Z5: pure twin of Z1
enum Z5Err { enum R { case a }; case request(reason: R) }
extension Z5Err.R { var z5desc: String? { return "r" } }
extension Z5Err { var z5outer: String? { switch self { case .request(let reason): return reason.z5desc } } }
func zDirect(_ r: Z2Err.R) -> String? { r.z2desc }
func zDirect2(_ r: Z2Err) -> String? { if case .request(let q) = r { return zDirect(q) }; return nil }
func zDirect3(_ r: Z2Err) -> String? { switch r { case .request(let q): let w: Z2Err.R = q; return w.z2desc } }
func zDirect4(_ r: Z2Err) -> String? { switch r { case .request(let q): return zDirect(q) } }
func zDirect5(_ r: Z2Err) -> String? { switch r { case .request(let q): return q.z2desc } }
