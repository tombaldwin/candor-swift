// N8: an implicitly-unwrapped stored property of a CONCRETE (nested) type; the member call binds the enclosing
// method of the same name (field shape: a benchmark's `self.clientHandler.run()` over `SendableView!`)
final class NOuter { struct NView { func run() -> Int { mark("N8_view_run"); return 1 } } }
struct NPlainView { func run() -> Int { mark("N8_plain_run"); return 1 } }
final class NBench {
    var hIUO: NOuter.NView! = NOuter.NView()
    var hOpt: NOuter.NView? = NOuter.NView()
    var hPlain: NOuter.NView = NOuter.NView()
    var pIUO: NPlainView! = NPlainView()
    func run() -> Int { self.hIUO.run() }
    func bareRun() -> Int { hIUO.run() }
    func optRun() -> Int { self.hOpt!.run() }
    func plainRun() -> Int { self.hPlain.run() }
    func topRun() -> Int { self.pIUO.run() }
}
struct NQView { func run() -> Int { 1 } }
final class NBenchQ { var hq: NQView! = NQView(); func run() -> Int { self.hq.run() } }
