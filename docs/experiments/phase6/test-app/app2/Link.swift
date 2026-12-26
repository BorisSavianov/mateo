import CryptoKit
import Foundation
import Network

/// How fast a move would travel between the two devices. Runs only if asked for.
func linkParameters(_ peer: Bool) -> NWParameters {
  let key = SymmetricKey(data: SHA256.hash(data: Data("bench-only".utf8))), tls = NWProtocolTLS.Options(); let k = key.withUnsafeBytes { DispatchData(bytes: $0) }, id = Data("bench".utf8).withUnsafeBytes { DispatchData(bytes: $0) }
  sec_protocol_options_add_pre_shared_key(tls.securityProtocolOptions, k as __DispatchData, id as __DispatchData); sec_protocol_options_append_tls_ciphersuite(tls.securityProtocolOptions, tls_ciphersuite_t(rawValue: UInt16(TLS_PSK_WITH_AES_128_GCM_SHA256))!)
  let tcp = NWProtocolTCP.Options(); tcp.noDelay = true; let p = NWParameters(tls: tls, tcp: tcp); p.includePeerToPeer = peer; return p }
@MainActor func linkTest(_ role: String) async {
  let q = DispatchQueue(label: "link", qos: .userInitiated), peer = option("p2p") != "no"
  if role == "host" {
    let l = try! NWListener(using: linkParameters(peer)); l.service = NWListener.Service(name: "bench", type: "_benchtest._tcp"); l.stateUpdateHandler = { Out.p("R|link|listener \($0)") }
    l.newConnectionHandler = { c in Out.p("R|link|someone connects"); c.start(queue: q); @Sendable func echo() { c.receive(minimumIncompleteLength: 64, maximumLength: 64) { d, _, end, e in if let d, !d.isEmpty { c.send(content: d, completion: .contentProcessed { _ in }) }; if e == nil && !end { echo() } } }; echo() }
    l.start(queue: q); try? await Task.sleep(for: .seconds(Double(option("seconds") ?? "120")!)); l.cancel(); return }
  let t0 = mono(); let b = NWBrowser(for: .bonjour(type: "_benchtest._tcp", domain: nil), using: { let p = NWParameters.tcp; p.includePeerToPeer = peer; return p }())
  let found: NWEndpoint? = await withCheckedContinuation { c in nonisolated(unsafe) var done = false; b.stateUpdateHandler = { Out.p("R|link|browser \($0)") }; b.browseResultsChangedHandler = { r, _ in if let x = r.first, !done { done = true; c.resume(returning: x.endpoint) } }; b.start(queue: q); q.asyncAfter(deadline: .now() + 60) { if !done { done = true; c.resume(returning: nil) } } }
  guard let found else { Out.p("R|link|nobody found in 60 s"); return }; Out.p("R|link|found after \(ms(mono() - t0))"); b.cancel()
  for round in 0..<5 { let t = mono(); let c = NWConnection(to: found, using: linkParameters(peer)); let ok: Bool = await withCheckedContinuation { k in nonisolated(unsafe) var done = false; c.stateUpdateHandler = { s in if done { return }; if case .ready = s { done = true; k.resume(returning: true) }; if case .failed(let e) = s { done = true; Out.p("R|link|failed \(e)"); k.resume(returning: false) } }; c.start(queue: q) }
    guard ok else { return }; let up = mono() - t
    func ping(_ n: Int, _ gap: Double) async -> [Double] { var x: [Double] = []; for _ in 0..<n { let s = mono(); await withCheckedContinuation { (k: CheckedContinuation<Void, Never>) in c.send(content: Data(repeating: 7, count: 64), completion: .contentProcessed { _ in }); c.receive(minimumIncompleteLength: 64, maximumLength: 64) { _, _, _, _ in k.resume() } }; x.append(mono() - s); try? await Task.sleep(for: .seconds(gap)) }; return x }
    let one = await ping(1, 0); Out.p("R|link|round \(round)|connected in \(ms(up)), first answer \(ms(one[0]))|over \(c.currentPath?.availableInterfaces.map { "\($0.name) \($0.type)" }.joined(separator: ", ") ?? "?")")
    if round == 0 { Out.p("R|link|there and back, ten a second|\(stats(await ping(150, 0.1)))"); Out.p("R|link|there and back, one every 2 s|\(stats(await ping(20, 2)))"); Out.p("R|link|there and back, without a pause|\(stats(await ping(200, 0)))") }; c.cancel(); try? await Task.sleep(for: .seconds(0.5)) }
}
