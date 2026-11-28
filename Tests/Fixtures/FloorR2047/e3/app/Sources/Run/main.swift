import A
import B
let d = CommandLine.arguments[1]
let a = A.H(); let b = B.H()
print("A:", a.goA(d + "/goA"), a.goASelf(d + "/goASelf"), a.goAc(d + "/goAc"))
b.goB(d + "/goB"); b.goBSelf(d + "/goBSelf"); b.goBn(d + "/goBn"); b.goBc(d + "/goBc")
