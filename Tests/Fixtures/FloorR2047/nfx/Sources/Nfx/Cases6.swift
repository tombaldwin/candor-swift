import Foundation
// N6: a member of an in-package protocol's extension, reached on a PLATFORM type that conforms in-package
protocol NLoudP {}
extension NLoudP { func nLoudP() -> Int { mark("N6_proto_ext"); return 1 } }
extension Bundle: NLoudP {}
func nPlatProtoExt() -> Int { Bundle.main.nLoudP() }
func nPlatProtoExtParam(_ b: Bundle) -> Int { b.nLoudP() }
extension Bundle { func nLoudDirect() -> Int { mark("N6_direct_ext"); return 1 } }
func nPlatDirectExt() -> Int { Bundle.main.nLoudDirect() }
func nPlatWrapParam(_ b: Bundle) -> Int { b.nx.nBundleLoud }
