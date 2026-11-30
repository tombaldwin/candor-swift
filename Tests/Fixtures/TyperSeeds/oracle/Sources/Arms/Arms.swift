func a() {}
func b() {}
func c() {}
func d() {}
public func arms() {
#if PLANNED_FLAG
    a()
#else
    b()
#endif
#if hasAttribute(available)
    c()
#endif
#if canImport(NoSuchModuleCandorXYZ)
    d()
#endif
}
public func callsLocal(_ g: () -> Void) { g() }
