import Foundation
import CryptoKit

struct Saves {
    let live: URL
    let root: URL
    private let fs = FileManager.default
    private func failure(_ message:String) -> Error {
        NSError(domain:"Save Manager",code:1,userInfo:[NSLocalizedDescriptionKey:message])
    }
    func prepare() throws {
        try fs.createDirectory(at:root,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    }
    func history() throws -> [URL] {
        try prepare()
        return try fs.contentsOfDirectory(at:root,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
            .filter { $0.lastPathComponent.hasPrefix("OutRun ") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    private func hashes(_ folder:URL) throws -> [String:String] {
        var result = [String:String]()
        func walk(_ url:URL,_ relative:String) throws {
            let info = try url.resourceValues(forKeys:[.isSymbolicLinkKey,.isDirectoryKey,.isRegularFileKey])
            guard info.isSymbolicLink != true else { throw failure("Linked files are unsupported.") }
            if info.isDirectory == true {
                for child in try fs.contentsOfDirectory(at:url,includingPropertiesForKeys:nil) where child.lastPathComponent != ".DS_Store" {
                    try walk(child,relative + "/" + child.lastPathComponent)
                }
            } else {
                guard info.isRegularFile == true else { throw failure("Unexpected save file type.") }
                let bytes = try Data(contentsOf:url)
                if relative.hasSuffix("/outrunsp_save.bin") && bytes.isEmpty { throw failure("Empty save file.") }
                result[relative] = SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
            }
        }
        try walk(folder,"")
        guard !result.isEmpty else { throw failure("No progress to back up yet. Play a race first.") }
        return result
    }
    @discardableResult func verify(_ folder:URL) throws -> [String:String] {
        let expected = try JSONDecoder().decode([String:String].self,from:Data(contentsOf:folder.appendingPathComponent("checksums.json")))
        guard try hashes(folder.appendingPathComponent("userdata")) == expected else { throw failure("Backup verification failed. Try another date.") }
        return expected
    }
    @discardableResult func backup(_ reason:String) throws -> URL {
        try prepare()
        let before = try hashes(live)
        let id = UUID().uuidString
        let stage = root.appendingPathComponent("." + id)
        try fs.createDirectory(at:stage,withIntermediateDirectories:false)
        defer { try? fs.removeItem(at:stage) }
        try fs.copyItem(at:live,to:stage.appendingPathComponent("userdata"))
        try JSONEncoder().encode(before).write(to:stage.appendingPathComponent("checksums.json"))
        guard try verify(stage) == before, try hashes(live) == before else { throw failure("Progress changed during backup. Please retry.") }
        let date = DateFormatter()
        date.locale = Locale(identifier:"en_US_POSIX")
        date.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
        let target = root.appendingPathComponent("OutRun " + date.string(from:Date()) + " " + reason + " " + id.prefix(8))
        try fs.moveItem(at:stage,to:target)
        return target
    }
    // Only rotate complete, verified snapshots created by the automatic path.
    func automatic(recycle: (URL) throws -> Void = { url in
        try FileManager.default.trashItem(at:url,resultingItemURL:nil)
    }) throws {
        let current = try hashes(live)
        guard current.keys.contains(where: { $0.hasSuffix("/outrunsp_save.bin") }) else {
            throw failure("No race save found. Existing backups were kept.")
        }
        let newest = try history().first
        let protected: URL
        if let newest = newest, (try? verify(newest)) == current, try hashes(live) == current {
            protected = newest
        } else {
            protected = try backup("Automatic")
        }
        guard try verify(protected) == current else { return }
        let pattern = #"^OutRun [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}\.[0-9]{2}\.[0-9]{2}\.[0-9]{3} Automatic [A-F0-9]{8}$"#
        var count = 0
        for item in try history() {
            guard item.lastPathComponent.range(of:pattern,options:.regularExpression) != nil,
                  (try? item.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink) == false,
                  let contents = try? fs.contentsOfDirectory(atPath:item.path),
                  Set(contents).subtracting([".DS_Store"]) == Set(["userdata","checksums.json"]),
                  let verified = try? verify(item),
                  verified.keys.contains(where: { $0.hasSuffix("/outrunsp_save.bin") }) else { continue }
            count += 1
            if count > 10 && item.lastPathComponent != protected.lastPathComponent {
                do { try recycle(item) }
                catch { throw failure("Backup verified, but older backups could not be moved to Trash.") }
            }
        }
    }
    func restore(_ folder:URL) throws {
        let expected = try verify(folder)
        guard expected.keys.contains(where: { $0.hasSuffix("/outrunsp_save.bin") }) else { throw failure("This snapshot has no race save. Choose another date.") }
        let stage = live.deletingLastPathComponent().appendingPathComponent(".restore-" + UUID().uuidString)
        try fs.copyItem(at:folder.appendingPathComponent("userdata"),to:stage)
        defer { try? fs.removeItem(at:stage) }
        guard try hashes(stage) == expected else { throw failure("Restore copy failed verification.") }
        if fs.fileExists(atPath:live.path) {
            let safety = try backup("Before restore")
            guard try hashes(live) == verify(safety) else { throw failure("Progress changed. Please retry.") }
            guard renamex_np(stage.path,live.path,UInt32(RENAME_SWAP)) == 0 else { throw failure("Could not swap save folders. Your current progress is unchanged.") }
        } else {
            try fs.moveItem(at:stage,to:live)
        }
    }
}
