import CZ
public func version() -> String { String(cString: zlibVersion()) }
