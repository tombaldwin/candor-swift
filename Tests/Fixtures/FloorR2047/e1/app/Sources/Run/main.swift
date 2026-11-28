import B
let h = H(); let d = CommandLine.arguments[1]
h.e1bare(d + "/e1bare"); h.e1self(d + "/e1self"); h.e1bareQ(d + "/e1bareQ"); h.e1selfQ(d + "/e1selfQ")
print("rev:", h.e1rev(d + "/e1rev"), h.e1revSelf(d + "/e1revSelf"))
h.e2bare(d + "/e2bare"); h.e2self(d + "/e2self"); h.e2bareQ(d + "/e2bareQ"); h.e2selfQ(d + "/e2selfQ")
