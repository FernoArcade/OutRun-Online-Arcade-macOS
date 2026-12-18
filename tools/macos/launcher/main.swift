import AppKit

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser.appendingPathComponent(".fernoarcade/outrun/1.1.0-beta.1")
let game = home.appendingPathComponent("out/mac-app/OutRun.app")
let logURL = home.appendingPathComponent("build.log")
let imported = home.appendingPathComponent("private/assets/default.xex")
func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

struct Passenger {
    let original: URL
    let installed: URL
    struct Entry {
        let url: URL
        let standard, japanese, current: Data
    }

    func read() throws -> [Entry] {
        var result = [Entry]()
        for model in ["G00","GH00"] {
            let names = ["Chr/CHR_DR_\(model)_USA.bin", "Media/CHR_DR_\(model)_USA.bin",
                         "Chr/obj_chr_dr_\(model.lowercased())_usa_smt.sz"]
            for name in names {
                let alternate = name.replacingOccurrences(of:"_USA",with:"",options:.caseInsensitive)
                let url = installed.appendingPathComponent(name)
                let a = try Data(contentsOf:original.appendingPathComponent(name))
                let b = try Data(contentsOf:original.appendingPathComponent(alternate))
                let c = try Data(contentsOf:url)
                guard a.count > 1024, b.count > 1024, a != b, c == a || c == b else {
                    throw NSError(domain:"Passenger",code:1,userInfo:[NSLocalizedDescriptionKey:
                        "Unexpected passenger data in \(name). Existing files were left alone."])
                }
                result.append(Entry(url:url,standard:a,japanese:b,current:c))
            }
        }
        return result
    }

    func apply(japanese: Bool) throws {
        let entries = try read()
        var written = [Entry]()
        do {
            for entry in entries {
                let desired = japanese ? entry.japanese : entry.standard
                if desired == entry.current { continue }
                try desired.write(to:entry.url,options:.atomic)
                written.append(entry)
                guard try Data(contentsOf:entry.url) == desired else { throw CocoaError(.fileWriteUnknown) }
            }
        } catch {
            var failed = false
            for entry in written.reversed() {
                do { try entry.current.write(to:entry.url,options:.atomic) }
                catch { failed = true }
            }
            if failed {
                throw NSError(domain:"Passenger",code:2,userInfo:[NSLocalizedDescriptionKey:
                    "Some files could not be restored. Choose Original and retry before playing."])
            }
            throw error
        }
    }
}

class Launcher: NSObject, NSApplicationDelegate {
    let passenger = Passenger(original:home.appendingPathComponent("private/assets"),
                              installed:game.appendingPathComponent("Contents/MacOS/assets"))
    let outfit = NSSegmentedControl(labels:["Original","Japanese"],trackingMode:.selectOne,target:nil,action:nil)
    var busy = false
    var timer: Timer?
    var job: Process?
    let window = NSWindow(contentRect: NSRect(x:0,y:0,width:600,height:400),
                          styleMask:[.titled,.miniaturizable], backing:.buffered, defer:false)
    let status = NSTextField(labelWithString:"Preparing your game…")
    let bar = NSProgressIndicator()
    func ask(_ title:String,_ body:String,_ buttons:[String]) -> Int {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = body
        for b in buttons { alert.addButton(withTitle:b) }
        return alert.runModal().rawValue - 1000
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        if watching && ask("Skip automatic backup?","Keep the launcher open until OutRun closes to back up your progress.",["Keep Open","Quit"]) != 1 { return .terminateCancel }
        if busy {
            _ = ask("Setup is running","Let setup finish before quitting. You can minimize this window.",["Continue"])
            return .terminateCancel
        }
        return .terminateNow
    }
    let saves = Saves(live:game.appendingPathComponent("Contents/MacOS/userdata"),
                      root:home.deletingLastPathComponent().appendingPathComponent("Save Backups"))
    let backupLabel = NSTextField(labelWithString:"")
    var watching = false
    var gameRunning:Bool {
        NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == "io.github.outrun-recomp.macos" || $0.executableURL?.lastPathComponent == "outrun"
        }
    }
    func refreshBackup() {
        backupLabel.font = .systemFont(ofSize:12,weight:.medium)
        backupLabel.textColor = .secondaryLabelColor
        do {
            guard let last = try saves.history().first else {
                backupLabel.stringValue = "No launcher backup yet • Auto-backup after play"
                return
            }
            let files = try saves.verify(last)
            let full = files.keys.contains { $0.hasSuffix("/outrunsp_save.bin") }
            backupLabel.stringValue = (full ? "✓ Verified local backup • " : "Partial backup (no race save) • ") + last.lastPathComponent.dropFirst(7).prefix(19)
            backupLabel.textColor = full ? .systemGreen : .systemOrange
        } catch {
            backupLabel.stringValue = "Backup unavailable • Open Save Manager"
            backupLabel.textColor = .systemOrange
        }
    }
    @objc func manage() {
        while true {
            refreshBackup()
            let choice = ask("Save Manager",backupLabel.stringValue +
                "\n\nLocal backups include progress, achievements and leaderboards. Settings stay unchanged. Keep the launcher running for automatic backups after play.\n\nUnchanged saves are skipped. The latest 10 verified automatic backups stay here. Older ones go to Trash. Manual and pre-restore copies are kept.",
                ["Back Up Now","Restore…","Open Backup Folder","Done"])
            if choice < 0 || choice == 3 { return }
            do {
                if choice == 2 {
                    try saves.prepare()
                    NSWorkspace.shared.open(saves.root)
                    return
                }
                guard !gameRunning else { _ = ask("Quit OutRun first","Wait for the game to close.",["OK"]); return }
                if choice == 0 {
                    try saves.backup("Manual")
                    refreshBackup()
                    _ = ask("Backup verified",backupLabel.stringValue,["OK"])
                    return
                }
                let history = try saves.history()
                guard !history.isEmpty else { _ = ask("No backups yet","Use Back Up Now first.",["OK"]); continue }
                let picker = NSPopUpButton(frame:NSRect(x:0,y:0,width:370,height:28))
                picker.addItems(withTitles:history.map { String($0.lastPathComponent.dropFirst(7).dropLast(9)) })
                let alert = NSAlert()
                alert.messageText = "Restore a backup"
                alert.informativeText = "Choose a local snapshot. Dates use your Mac’s local time."
                alert.accessoryView = picker
                alert.addButton(withTitle:"Cancel")
                alert.addButton(withTitle:"Continue")
                guard alert.runModal() == .alertSecondButtonReturn else { continue }
                let chosen = history[picker.indexOfSelectedItem]
                try saves.verify(chosen)
                guard ask("Replace current progress?",chosen.lastPathComponent +
                    "\n\nThis replaces saves, leaderboards and achievements. Existing progress will be backed up first.",["Cancel","Restore"]) == 1 else { continue }
                guard !gameRunning else { _ = ask("Quit OutRun first","Restore cancelled.",["OK"]); return }
                try saves.restore(chosen)
                refreshBackup()
                _ = ask("Progress restored",chosen.lastPathComponent,["OK"])
                return
            } catch { _ = ask("Save Manager couldn’t finish",error.localizedDescription,["OK"]) }
        }
    }
    func monitor(_ process:NSRunningApplication) {
        watching = true
        timer = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { timer in
            guard process.isTerminated else { return }
            timer.invalidate()
            self.watching = false
            do {
                if !self.gameRunning {
                    try self.saves.automatic()
                    self.quit()
                    return
                }
                _ = self.ask("Backup skipped","Another OutRun session is running. Back up manually after closing it.",["OK"])
            } catch {
                NSApp.activate(ignoringOtherApps:true)
                _ = self.ask("Automatic backup needs attention",error.localizedDescription + "\nReopen Save Manager to retry.",["OK"])
            }
            self.quit()
        }
    }
    func quit() { NSApp.terminate(nil) }
    func play() {
        NSWorkspace.shared.openApplication(at:game,configuration:.init()) { process,error in
            DispatchQueue.main.async {
                if let e = error {
                    _ = self.ask("Couldn’t open OutRun",e.localizedDescription,["Show App"])
                    NSWorkspace.shared.activateFileViewerSelecting([game])
                }
                if let process = process { self.monitor(process) } else { self.quit() }
            }
        }
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.activate(ignoringOtherApps:true)
        if let portrait = Bundle.main.url(forResource:"Clarissa",withExtension:"icns") {
            NSApp.applicationIconImage = NSImage(contentsOf:portrait)
            if exists(game) {
                let target = game.appendingPathComponent("Contents/Resources/OutRun.icns")
                if !exists(target) {
                    do {
                        try fm.copyItem(at:portrait,to:target)
                        try fm.setAttributes([.modificationDate: Date()],ofItemAtPath:game.path)
                        NSWorkspace.shared.noteFileSystemChanged(game.path)
                    } catch {
                        _ = ask("Couldn’t add the game icon",error.localizedDescription,["Continue"])
                    }
                }
            }
        }
        let menu = NSMenu()
        let item = menu.addItem(withTitle:"OutRun",action:nil,keyEquivalent:"")
        let sub = NSMenu()
        sub.addItem(withTitle:"Quit",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.submenu = sub
        NSApp.mainMenu = menu
        window.title = "OutRun  •  Apple Silicon  •  1.3.0 Beta 2  •  Save Manager"
        window.center()
        let heading = NSTextField(labelWithString:"Building OutRun Online Arcade")
        heading.font = .boldSystemFont(ofSize:21)
        let note = NSTextField(labelWithString:"The first build can take a while. Next time, just press Play.")
        note.font = .systemFont(ofSize:12)
        let button = NSButton(title:"Show Build Log",target:self,action:#selector(showLog))
        let stack = NSStackView(views:[heading,status,bar,note,button])
        stack.orientation = .vertical
        stack.spacing = 12
        bar.widthAnchor.constraint(equalToConstant:415).isActive = true
        bar.isIndeterminate = true
        stack.frame = NSRect(x:12,y:10,width:576,height:180)
        let coast = NSImageView(frame:NSRect(x:0,y:200,width:600,height:200))
        coast.image = NSImage(contentsOf:Bundle.main.resourceURL!.appendingPathComponent("Coast.png"))
        coast.imageScaling = .scaleProportionallyUpOrDown
        coast.setAccessibilityLabel("Clarissa and a red convertible on the coast")
        window.contentView?.addSubview(coast)
        window.contentView?.addSubview(stack)
        if exists(game) {
            heading.stringValue = "OutRun Online Arcade"
            stack.spacing = 9
            status.isHidden = true
            outfit.selectedSegment = 0
            do {
                let entries = try passenger.read()
                if entries.allSatisfy({ $0.current == $0.japanese }) { outfit.selectedSegment = 1 }
                else if entries.contains(where:{ $0.current == $0.japanese }) { outfit.selectedSegment = -1 }
            } catch {
                outfit.isEnabled = false
                outfit.selectedSegment = -1
                outfit.toolTip = error.localizedDescription
            }
            outfit.setAccessibilityLabel("Passenger outfit")
            let row = NSStackView(views:[NSTextField(labelWithString:"Passenger outfit"),outfit])
            row.orientation = .horizontal
            stack.insertArrangedSubview(row,at:1)
            bar.isHidden = true
            note.stringValue = outfit.isEnabled ? "Applies on Play. Menu portraits and endings stay original." : "Outfit unavailable. Play will use the existing files."
            button.title = "Play"
            button.action = #selector(playFromPreview)
            button.keyEquivalent = "\r"
            let close = NSButton(title:"Close",target:self,action:#selector(closePreview))
            close.keyEquivalent = "\u{1b}"
            stack.removeArrangedSubview(button)
            button.removeFromSuperview()
            refreshBackup()
            stack.spacing = 6
            stack.addArrangedSubview(backupLabel)
            let manager = NSButton(title:"Save Manager…",target:self,action:#selector(manage))
            let actions = NSStackView(views:[close,manager,button])
            actions.orientation = .horizontal
            button.widthAnchor.constraint(equalToConstant:108).isActive = true
            stack.addArrangedSubview(actions)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps:true)
            return
        }
        start()
    }
    @objc func playFromPreview() {
        if NSWorkspace.shared.runningApplications.contains(where: {
            $0.bundleIdentifier == "io.github.outrun-recomp.macos" || $0.executableURL?.lastPathComponent == "outrun"
        }) {
            _ = ask("OutRun is running","Quit the game before choosing an outfit and pressing Play.",["OK"])
            return
        }
        if outfit.isEnabled {
            guard outfit.selectedSegment >= 0 else {
                _ = ask("Choose a passenger outfit","Select Original or Japanese to finish a partial switch.",["OK"])
                return
            }
            do { try passenger.apply(japanese:outfit.selectedSegment == 1) }
            catch {
                _ = ask("Couldn’t switch passenger outfit",error.localizedDescription,["OK"])
                return
            }
        }
        window.orderOut(nil)
        play()
    }
    @objc func closePreview() { quit() }
    @objc func showLog() { NSWorkspace.shared.activateFileViewerSelecting([logURL]) }
    func start() {
        guard exists(URL(fileURLWithPath:"/opt/homebrew/bin/brew")),
              exists(URL(fileURLWithPath:"/Library/Developer/CommandLineTools/usr/bin/clang")) ||
              exists(URL(fileURLWithPath:"/Applications/Xcode.app")) else {
            if ask("Install the build tools first","Setup requires Homebrew and Xcode Command Line Tools. See the included guide, then reopen the launcher.",["Open Guide","Quit"]) == 0 {
                NSWorkspace.shared.open(Bundle.main.resourceURL!.appendingPathComponent("Start Here.txt"))
            }
            quit(); return
        }
        var args = [Bundle.main.resourceURL!.appendingPathComponent("setup.sh").path,home.path]
        if !exists(imported) {
            let choice = ask("Set up OutRun Online Arcade",
              "Choose your unmodified 0.0.1.5 game folder containing default.xex, or the original Xbox 360 base package. Setup copies the game locally, downloads build dependencies and installs missing Homebrew packages. Your original files stay in place.",
              ["Choose Game Files…","Cancel"])
            guard choice == 0 else { quit(); return }
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.prompt = "Use for Setup"
            panel.message = "Select the extracted game folder or a single XBLA package file."
            guard panel.runModal() == .OK, let url = panel.url else { quit(); return }
            args.append(url.path)
        } else if ask("Resume setup?","Your imported game files are available. Continue downloading and building dependencies.",["Resume","Quit"]) != 0 { quit(); return }
        do {
            try fm.createDirectory(at:home,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            try Data().write(to:logURL,options:.atomic)
            let output = try FileHandle(forWritingTo:logURL)
            let p = Process()
            p.executableURL = URL(fileURLWithPath:"/bin/bash")
            p.arguments = args
            p.standardOutput = output
            p.standardError = output
            p.standardInput = FileHandle.nullDevice
            p.currentDirectoryURL = home
            p.terminationHandler = { task in
                DispatchQueue.main.async { self.finish(task.terminationStatus) }
            }
            try p.run()
            job = p
            busy = true
            window.makeKeyAndOrderFront(nil)
            bar.startAnimation(nil)
            timer = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { _ in
                if let handle = try? FileHandle(forReadingFrom:logURL) {
                    defer { try? handle.close() }
                    let size = handle.seekToEndOfFile()
                    handle.seek(toFileOffset:size > 8192 ? size - 8192 : 0)
                    let lines = String(decoding:handle.readDataToEndOfFile(),as:UTF8.self).split(separator:"\n")
                    if let step = lines.last(where:{$0.hasPrefix("== ") || $0.hasPrefix("[")}) {
                        self.status.stringValue = String(step.prefix(52))
                    }
                }
            }
        } catch {
            _ = ask("Setup couldn’t start",error.localizedDescription,["Close"])
            quit()
        }
    }
    func finish(_ code:Int32) {
        timer?.invalidate()
        busy = false
        window.orderOut(nil)
        if code == 0 && exists(game) { play(); return }
        let lines = (try? String(contentsOf:logURL,encoding:.utf8))?.split(separator:"\n") ?? []
        let why = lines.last(where:{$0.hasPrefix("Import failed:") || $0.hasPrefix("fatal:") ||
            $0.contains("Unable to reserve the 4gb") || $0.contains("error:")}) ?? lines.last ?? "See the build log for details."
        switch ask("Setup stopped",String(why.prefix(240)),["Retry","Show Log","Quit"]) {
        case 0: start()
        case 1: showLog(); quit()
        default: quit()
        }
    }
}
let app = NSApplication.shared
let delegate = Launcher()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
