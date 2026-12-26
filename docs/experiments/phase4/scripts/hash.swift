import CryptoKit
import Foundation
let u = URL(fileURLWithPath: CommandLine.arguments[1])
for _ in 0..<3 { let t = ContinuousClock.now; let d = try! Data(contentsOf: u, options: .alwaysMapped); let h = SHA256.hash(data: d); print(d.count, h.prefix(6).map { String(format: "%02x", $0) }.joined(), t.duration(to: .now)) }
