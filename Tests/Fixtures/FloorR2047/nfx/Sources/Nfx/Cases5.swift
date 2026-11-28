import Foundation
// N5: the `.af`-style extension point: a protocol-extension property returns a generic wrapper, and the member is
// declared in a CONSTRAINED extension of the wrapper (field shape: `Bundle.main.af.certificates`, which reads files)
public struct NExt<Base> { public let base: Base; init(_ b: Base) { base = b } }
public protocol NExtended { associatedtype B; var nx: NExt<B> { get } }
extension NExtended { public var nx: NExt<Self> { NExt(self) } }
final class NHost: NExtended {}
extension NExt where Base: NHost { var nLoudWrapped: Int { mark("N5_wrapped"); return 1 } }
extension NExt where Base == NQuietHost { var nQuietWrapped: Int { return 1 } }
final class NQuietHost: NExtended {}
func nWrapBody(_ h: NHost) -> Int { h.nx.nLoudWrapped }
func nWrapDefault(_ x: Int = NHost().nx.nLoudWrapped) -> Int { x }
func nWrapDefaultCaller() -> Int { nWrapDefault() }
func nWrapQuiet(_ h: NQuietHost) -> Int { h.nx.nQuietWrapped }
// same with Bundle and an extension point named like the field's
extension Bundle: NExtended {}
extension NExt where Base: Bundle { var nBundleLoud: Int { mark("N5_bundle"); return 1 } }
func nBundleBody() -> Int { Bundle.main.nx.nBundleLoud }
