// N3: a DEFAULT-ARGUMENT expression performs the effect; Swift evaluates it in the caller that omits the argument
// (field shape: `init(certificates: [SecCertificate] = Bundle.main.af.certificates)`, which reads files)
func nLoudDefault() -> Int { mark("N3_default_fn"); return 1 }
struct NBox { var nLoudProp: Int { mark("N3_default_prop"); return 2 } }
extension Int { var nLoudLit: Int { mark("N3_default_ext"); return self } }
func nTakesDefault(_ x: Int = nLoudDefault()) -> Int { x }
func nTakesDefaultProp(_ x: Int = NBox().nLoudProp) -> Int { x }
struct NInit { let v: Int; init(v: Int = nLoudDefault()) { self.v = v } }
func nDefCaller() -> Int { nTakesDefault() }
func nDefPropCaller() -> Int { nTakesDefaultProp() }
func nDefInitCaller() -> Int { NInit().v }
func nDefExplicit() -> Int { nTakesDefault(5) }
func nQuietDefault() -> Int { 1 }
func nTakesQuiet(_ x: Int = nQuietDefault()) -> Int { x }
func nDefQuietCaller() -> Int { nTakesQuiet() }
// N4: a static stored property whose initialiser performs the effect (lazy global), read by a caller
struct NStat { static let nLoudStatic = nLoudDefault(); static let nQuietStatic = nQuietDefault() }
func nStatReader() -> Int { NStat.nLoudStatic }
func nStatQuietReader() -> Int { NStat.nQuietStatic }
