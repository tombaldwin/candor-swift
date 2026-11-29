#if canImport(Opt)
import Opt
public func shared() { opt() }
#else
public func shared() { print("no Opt on this platform") }
#endif
