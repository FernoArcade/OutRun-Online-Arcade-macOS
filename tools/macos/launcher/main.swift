import AppKit

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser.appendingPathComponent(".fernoarcade/outrun/1.1.0-beta.1")
let game = home.appendingPathComponent("out/mac-app/OutRun.app")
let logURL = home.appendingPathComponent("build.log")
let imported = home.appendingPathComponent("private/assets/default.xex")
func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

class Launcher: NSObject, NSApplicationDelegate {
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
        if busy {
            _ = ask("Setup is running","Let setup finish before quitting. You can minimize this window.",["Continue"])
            return .terminateCancel
        }
        return .terminateNow
    }
    func quit() { NSApp.terminate(nil) }
    func play() {
        NSWorkspace.shared.openApplication(at:game,configuration:.init()) { _,error in
            DispatchQueue.main.async {
                if let e = error {
                    _ = self.ask("Couldn’t open OutRun",e.localizedDescription,["Show App"])
                    NSWorkspace.shared.activateFileViewerSelecting([game])
                }
                self.quit()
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
        window.title = "OutRun  •  Apple Silicon  •  1.1.0 Beta 1  •  Clarissa 2"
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
            status.stringValue = "Your game is ready."
            bar.isHidden = true
            note.stringValue = "FernoArcade   •   Apple Silicon   •   MetalFX Spatial"
            button.title = "Play"
            button.action = #selector(playFromPreview)
            button.keyEquivalent = "\r"
            let close = NSButton(title:"Close",target:self,action:#selector(closePreview))
            close.keyEquivalent = "\u{1b}"
            stack.addArrangedSubview(close)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps:true)
            return
        }
        start()
    }
    @objc func playFromPreview() { window.orderOut(nil); play() }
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
