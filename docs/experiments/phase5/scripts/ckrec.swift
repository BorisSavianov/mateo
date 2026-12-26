// What an iCloud record costs and accepts, without touching iCloud: value types, size of the stored system part, unknown keys.
import CloudKit
import Foundation
let zone = CKRecordZone.ID(zoneName: "Library", ownerName: CKCurrentUserDefaultName)
func system(_ r: CKRecord) -> Int { let a = NSKeyedArchiver(requiringSecureCoding: true); r.encodeSystemFields(with: a); a.finishEncoding(); return a.encodedData.count }
func whole(_ r: CKRecord) -> Int { (try? NSKeyedArchiver.archivedData(withRootObject: r, requiringSecureCoding: true).count) ?? -1 }
let r = CKRecord(recordType: "Item", recordID: CKRecord.ID(recordName: "game-" + UUID().uuidString.lowercased(), zoneID: zone))
print("system part, new record:", system(r), "bytes")
r.encryptedValues["body"] = Data(repeating: 7, count: 2000); r["format"] = 1
print("system part, with 2 kB body:", system(r), "bytes; whole record", whole(r), "bytes")
print("changed keys:", r.changedKeys().sorted(), "| encrypted keys:", r.encryptedValues.allKeys(), "| plain keys:", r.allKeys())
r.encryptedValues["text"] = "abc"; r.encryptedValues["date"] = Date(); r.encryptedValues["number"] = 5; r.encryptedValues["list"] = ["a", "b"]; r.encryptedValues["blobs"] = [Data([1]), Data([2])]
print("accepted as encrypted:", r.encryptedValues.allKeys().sorted())
let a = NSKeyedArchiver(requiringSecureCoding: true); r.encodeSystemFields(with: a); a.finishEncoding()
let u = try NSKeyedUnarchiver(forReadingFrom: a.encodedData); u.requiresSecureCoding = true; let back = CKRecord(coder: u)!
print("restored from its system part:", back.recordID.recordName == r.recordID.recordName, "keys:", back.allKeys(), "tag:", back.recordChangeTag ?? "none")
