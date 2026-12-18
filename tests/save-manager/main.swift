import Foundation
let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let s = Saves(live:base.appendingPathComponent("userdata"),root:base.appendingPathComponent("backups"))
try FileManager.default.createDirectory(at:s.live,withIntermediateDirectories:true)
defer { try? FileManager.default.removeItem(at:base) }
let file = s.live.appendingPathComponent("outrunsp_save.bin")
try Data([1]).write(to:file)
let first = try s.backup("Manual")
try Data([2]).write(to:file)
try s.restore(first)
let value = try Data(contentsOf:file)
assert(value == Data([1]))
let safety = try s.history().first { $0.path.contains("Before restore") }!
let old = try Data(contentsOf:safety.appendingPathComponent("userdata/outrunsp_save.bin"))
assert(old == Data([2]))
try Data([3]).write(to:first.appendingPathComponent("userdata/outrunsp_save.bin"))
do { try s.restore(first); fatalError() } catch { print(error) }
let unchanged = try Data(contentsOf:file)
assert(unchanged == value)
print("PASS restore, safety backup, corrupt snapshot rejected")
var recycled = [URL]()
func rotate() throws {
    try s.automatic { item in
        try FileManager.default.moveItem(at:item,to:base.appendingPathComponent(item.lastPathComponent))
        recycled.append(item)
    }
}
for i in 4...16 {
    try Data([UInt8(i)]).write(to:file)
    try rotate()
    try rotate()
}
let remaining = try s.history()
assert(remaining.count == 12 && remaining.map{$0.lastPathComponent}.contains(first.lastPathComponent) && remaining.map{$0.lastPathComponent}.contains(safety.lastPathComponent))
assert(recycled.count == 3)
print("PASS 13 distinct saves, 13 duplicates skipped, 10 retained, manual and safety preserved")
