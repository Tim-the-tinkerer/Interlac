import AppKit
import SwiftUI

@main
struct MainEntry {
    static func main() {
        let args = CommandLine.arguments

        if args.contains("--self-test") {
            if let err = InterlacEngine.selfTest() {
                fputs("SELF-TEST FAILED: \(err)\n", stderr)
                exit(1)
            }
            print("SELF-TEST OK")
            exit(0)
        }

        if args.contains("--help") || args.contains("-h") {
            print(helpText)
            exit(0)
        }

        if args.contains("--render-chart") {
            renderChart(args)
            exit(0)
        }

        if args.contains("--build-font") {
            buildFont(args)
            exit(0)
        }

        if args.contains("--export-font-outlines") {
            exportFontOutlines(args)
            exit(0)
        }

        if args.contains("--to") || args.contains("--export") || args.contains("--in")
            || args.contains("--from-file") || hasBareText(args) {
            runCLI(args)
            exit(0)
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    private static let helpText = """
    Interlac — United Planets cipher (English → Interlac glyphs)

    Usage:
      Interlac                         Launch the app
      Interlac --self-test             Run mapping checks
      Interlac --to TEXT               Print the Latin key (1:1)
      Interlac TEXT                    Same as --to TEXT
      Interlac --to TEXT --export png --out file.png
      Interlac --to TEXT --export plain --out up.txt
      Interlac --in letter.txt
      Interlac --in letter.txt --export png --out letter.png
      Interlac --render-chart --out chart.png
      Interlac --build-font --out Fonts
      Interlac --export-font-outlines Fonts/interlac-outlines.json

    Import:
      --in PATH   Read English from a text file (also --from-file)

    Export:
      --export png|pdf|svg|plain|paired
      --out PATH  (or -o PATH)

    Font (1.3.0):
      --build-font --out DIR     Write Interlac (comic) + Interlac Unicode (export signs)
      --export-font-outlines P   Write outline JSON for the font builder

    Interlac is a 1:1 substitution cipher. Letters and digits become
    the official Legion of Super-Heroes / Who's Who glyphs. Capitals
    take a leading vertical bar. 6 is drawn as 4+1 and 7 as 4+2.
    """

    private static func hasBareText(_ args: [String]) -> Bool {
        !positionalText(in: args).isEmpty
    }

    private static func runCLI(_ args: [String]) {
        let text: String
        if let inPath = inPath(args) {
            do {
                let imported = try InterlacImporter.read(url: URL(fileURLWithPath: inPath))
                text = imported.text
                fputs("imported \(imported.filename) (\(imported.encodingName))\n", stderr)
            } catch {
                fputs("import error: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
        } else if args.contains("--to") {
            text = freeText(after: "--to", in: args)
        } else {
            let positional = positionalText(in: args)
            if looksLikeExistingFile(positional) {
                do {
                    let imported = try InterlacImporter.read(url: URL(fileURLWithPath: (positional as NSString).expandingTildeInPath))
                    text = imported.text
                    fputs("imported \(imported.filename) (\(imported.encodingName))\n", stderr)
                } catch {
                    fputs("import error: \(error.localizedDescription)\n", stderr)
                    exit(1)
                }
            } else {
                text = positional
            }
        }
        guard !text.isEmpty else {
            fputs("error: missing text (use --to TEXT or --in FILE)\n", stderr)
            exit(1)
        }

        let document = InterlacEngine.convert(text)
        let options = InterlacRenderOptions(showLatin: true)

        if args.contains("--export") || outPath(args) != nil {
            let format = parseExportFormat(args) ?? .paired
            if let path = outPath(args) {
                do {
                    try InterlacExporter.write(
                        document: document,
                        options: options,
                        format: format,
                        to: URL(fileURLWithPath: path)
                    )
                    fputs("exported \(format.rawValue) → \(path)\n", stderr)
                } catch {
                    fputs("export error: \(error.localizedDescription)\n", stderr)
                    exit(1)
                }
            } else {
                if format == .paired {
                    print(InterlacExporter.pairedText(document: document), terminator: "")
                } else if format == .plainText {
                    print(InterlacText.encode(document))
                } else if format == .rtf {
                    print(InterlacExporter.rtfString(document: document, unicodeLook: true))
                } else {
                    fputs("error: \(format.rawValue) export needs --out PATH\n", stderr)
                    exit(1)
                }
            }
            return
        }

        print(InterlacExporter.pairedText(document: document), terminator: "")
    }

    private static func renderChart(_ args: [String]) {
        let path = outPath(args) ?? "interlac-alphabet.png"
        let img = InterlacRenderer.chartImage(scale: 3)
        guard let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else {
            fputs("error: could not render chart\n", stderr)
            exit(1)
        }
        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("wrote \(path)")
        } catch {
            fputs("error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func buildFont(_ args: [String]) {
        let dir = URL(fileURLWithPath: outPath(args) ?? "Fonts")
        do {
            let urls = try InterlacFont.buildFontFiles(into: dir)
            for url in urls { print("wrote \(url.path)") }
        } catch {
            fputs("error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func exportFontOutlines(_ args: [String]) {
        let path = outPath(args)
            ?? args.dropFirst().first(where: { !$0.hasPrefix("-") && $0 != "--export-font-outlines" })
            ?? "Fonts/interlac-outlines.json"
        do {
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try InterlacFont.writeOutlines(to: url)
            print("wrote \(url.path)")
        } catch {
            fputs("error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func parseExportFormat(_ args: [String]) -> ExportFormat? {
        guard let i = args.firstIndex(of: "--export"), i + 1 < args.count else {
            return nil
        }
        guard let format = ExportFormat.parse(args[i + 1]) else {
            fputs("error: unknown --export \(args[i + 1]) (png|pdf|svg|plain|paired)\n", stderr)
            exit(1)
        }
        return format
    }

    private static func outPath(_ args: [String]) -> String? {
        if let i = args.firstIndex(of: "--out"), i + 1 < args.count { return args[i + 1] }
        if let i = args.firstIndex(of: "-o"), i + 1 < args.count { return args[i + 1] }
        return nil
    }

    private static func inPath(_ args: [String]) -> String? {
        if let i = args.firstIndex(of: "--in"), i + 1 < args.count { return args[i + 1] }
        if let i = args.firstIndex(of: "--from-file"), i + 1 < args.count { return args[i + 1] }
        return nil
    }

    private static func looksLikeExistingFile(_ text: String) -> Bool {
        let expanded = (text as NSString).expandingTildeInPath
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir) && !isDir.boolValue
    }

    private static func positionalText(in args: [String]) -> String {
        let skipPairs: Set<String> = ["--export", "--out", "-o", "--to", "--in", "--from-file"]
        var parts: [String] = []
        var i = 1
        while i < args.count {
            let a = args[i]
            if skipPairs.contains(a) {
                i += 2
                continue
            }
            if a.hasPrefix("-") {
                i += 1
                continue
            }
            parts.append(a)
            i += 1
        }
        return parts.joined(separator: " ")
    }

    private static func freeText(after flag: String, in args: [String]) -> String {
        guard let idx = args.firstIndex(of: flag) else { return "" }
        let skipPairs: Set<String> = ["--export", "--out", "-o", "--in", "--from-file"]
        var parts: [String] = []
        var i = idx + 1
        while i < args.count {
            let a = args[i]
            if skipPairs.contains(a), i + 1 < args.count {
                i += 2
                continue
            }
            if a.hasPrefix("-") {
                i += 1
                continue
            }
            parts.append(a)
            i += 1
        }
        return parts.joined(separator: " ")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var pendingOpenURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        InterlacFont.registerBundledForThisApp()
        buildMainMenu()

        let hosting = NSHostingView(rootView: ContentView())
        let root = FileDropRootView(hostingView: hosting)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1040, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Interlac"
        window.backgroundColor = NSColor(red: 0.055, green: 0.08, blue: 0.125, alpha: 1)
        window.contentView = root
        window.minSize = NSSize(width: 820, height: 520)
        window.center()
        window.setFrameAutosaveName("InterlacMainWindow")
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window

        if let url = pendingOpenURLs.first {
            NotificationCenter.default.post(name: .interlacImportURL, object: url)
            pendingOpenURLs.removeAll()
        }
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        openImported(URL(fileURLWithPath: filename))
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first {
            openImported(url)
        }
    }

    private func openImported(_ url: URL) {
        guard window != nil else {
            pendingOpenURLs = [url]
            return
        }
        NotificationCenter.default.post(name: .interlacImportURL, object: url)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    @objc private func copyOutput(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacCopyImage, object: nil)
    }

    @objc private func copyKey(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacCopy, object: nil)
    }

    @objc private func clearText(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacClear, object: nil)
    }

    @objc private func loadSample(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacSample, object: nil)
    }

    @objc private func importFile(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacImport, object: nil)
    }

    @objc private func exportDefault(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: nil)
    }

    @objc private func exportPNG(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.png)
    }

    @objc private func exportPDF(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.pdf)
    }

    @objc private func exportSVG(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.svg)
    }

    @objc private func exportPlain(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.plainText)
    }

    @objc private func exportRTF(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.rtf)
    }

    @objc private func copyFormatted(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacCopyRTF, object: nil)
    }

    @objc private func exportPaired(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExport, object: ExportFormat.paired)
    }

    @objc private func copyInterlacText(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacCopyText, object: nil)
    }

    @objc private func exportChart(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacChart, object: nil)
    }

    @objc private func installFont(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacInstallFont, object: nil)
    }

    @objc private func exportFont(_ sender: Any?) {
        NotificationCenter.default.post(name: .interlacExportFont, object: nil)
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(
            withTitle: "About Interlac",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(
            withTitle: "Hide Interlac",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthers = appMenu.addItem(
            withTitle: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(
            withTitle: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(
            withTitle: "Quit Interlac",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu
        let openItem = fileMenu.addItem(
            withTitle: "Import…",
            action: #selector(importFile(_:)),
            keyEquivalent: "o"
        )
        openItem.target = self
        fileMenu.addItem(NSMenuItem.separator())
        let exportItem = fileMenu.addItem(
            withTitle: "Export…",
            action: #selector(exportDefault(_:)),
            keyEquivalent: "e"
        )
        exportItem.target = self
        let exportAs = NSMenuItem(title: "Export As", action: nil, keyEquivalent: "")
        let exportAsMenu = NSMenu(title: "Export As")
        exportAs.submenu = exportAsMenu
        let formats: [(String, Selector)] = [
            ("PNG Image…", #selector(exportPNG(_:))),
            ("PDF…", #selector(exportPDF(_:))),
            ("SVG…", #selector(exportSVG(_:))),
            ("Plain Text…", #selector(exportPlain(_:))),
            ("Formatted RTF…", #selector(exportRTF(_:))),
            ("Paired Text…", #selector(exportPaired(_:))),
        ]
        for (title, sel) in formats {
            let item = exportAsMenu.addItem(withTitle: title, action: sel, keyEquivalent: "")
            item.target = self
        }
        fileMenu.addItem(exportAs)
        let chartItem = fileMenu.addItem(
            withTitle: "Export Alphabet Chart…",
            action: #selector(exportChart(_:)),
            keyEquivalent: ""
        )
        chartItem.target = self
        fileMenu.addItem(NSMenuItem.separator())
        let installFontItem = fileMenu.addItem(
            withTitle: "Install Interlac Fonts",
            action: #selector(installFont(_:)),
            keyEquivalent: ""
        )
        installFontItem.target = self
        let exportFontItem = fileMenu.addItem(
            withTitle: "Export Fonts…",
            action: #selector(exportFont(_:)),
            keyEquivalent: ""
        )
        exportFontItem.target = self
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "Edit")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(NSMenuItem.separator())
        let copyOut = editMenu.addItem(
            withTitle: "Copy Interlac Image",
            action: #selector(copyOutput(_:)),
            keyEquivalent: "c"
        )
        copyOut.keyEquivalentModifierMask = [.command, .shift]
        copyOut.target = self
        let copyRTF = editMenu.addItem(
            withTitle: "Copy Formatted for Pages",
            action: #selector(copyFormatted(_:)),
            keyEquivalent: "r"
        )
        copyRTF.keyEquivalentModifierMask = [.command, .shift]
        copyRTF.target = self
        let copyText = editMenu.addItem(
            withTitle: "Copy Interlac Text",
            action: #selector(copyInterlacText(_:)),
            keyEquivalent: "t"
        )
        copyText.keyEquivalentModifierMask = [.command, .shift]
        copyText.target = self
        let copyKeyItem = editMenu.addItem(
            withTitle: "Copy English Key",
            action: #selector(copyKey(_:)),
            keyEquivalent: ""
        )
        copyKeyItem.target = self
        let clearItem = editMenu.addItem(
            withTitle: "Clear",
            action: #selector(clearText(_:)),
            keyEquivalent: "k"
        )
        clearItem.target = self

        let convertMenuItem = NSMenuItem()
        mainMenu.addItem(convertMenuItem)
        let convertMenu = NSMenu(title: "Convert")
        convertMenuItem.submenu = convertMenu
        let sampleItem = convertMenu.addItem(
            withTitle: "Load Sample",
            action: #selector(loadSample(_:)),
            keyEquivalent: "l"
        )
        sampleItem.target = self

        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "Window")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenu.addItem(NSMenuItem.separator())
        windowMenu.addItem(
            withTitle: "Bring All to Front",
            action: #selector(NSApplication.arrangeInFront(_:)),
            keyEquivalent: ""
        )
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }
}
