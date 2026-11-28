import Foundation
let cells: [String: () -> Void] = [
  "nSubDirect": { _ = nSubDirect(NSub<NComps>()) }, "nSubMap": { _ = nSubMap(NSub<NComps>(), ["a"]) },
  "nSub2Direct": { _ = nSub2Direct(NSub2()) }, "nSub3Direct": { _ = nSub3Direct(NSub3()) }, "nSubQDirect": { _ = nSubQDirect(NSubQ<NComps>()) },
  "nBundleBody": { _ = nBundleBody() }, "nPlatWrapParam": { _ = nPlatWrapParam(Bundle.main) }, "nWrapBody": { _ = nWrapBody(NHost()) },
  "nWrapQuiet": { _ = nWrapQuiet(NQuietHost()) },
  "NBench.run": { _ = NBench().run() }, "NBench.bareRun": { _ = NBench().bareRun() }, "NBench.optRun": { _ = NBench().optRun() },
  "NBench.plainRun": { _ = NBench().plainRun() }, "NBench.topRun": { _ = NBench().topRun() }, "NBenchQ.run": { _ = NBenchQ().run() },
  "nPatSwitch": { _ = nPatSwitch(.v(NVal())) }, "nPatIf": { _ = nPatIf(.v(NVal())) }, "nPatExplicit": { _ = nPatExplicit(.v(NVal())) }, "nPatQ": { _ = nPatQ(.v(NVal())) },
]
for name in CommandLine.arguments.dropFirst() { cells[name]!() }
