import AppKit
import SwiftUI

struct ContentView: View {
    @State private var input = ""
    @State private var document = InterlacDocument(source: "", tokens: [])
    @State private var showLatin = true
    @State private var glyphSize: Double = 48
    @State private var lightPaper = false
    @State private var copiedFlash = false
    @State private var copiedTextFlash = false
    @State private var statusMessage: String?
    @State private var exportFormat: ExportFormat = .png
    @State private var dropTargeted = false
    @State private var importedName: String?
    @FocusState private var inputFocused: Bool

    private let sample = """
    The United Planets
    Legion of Super-Heroes
    Earth, 2976
    """

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private var renderOptions: InterlacRenderOptions {
        if lightPaper {
            return InterlacRenderOptions(
                glyphSize: CGFloat(glyphSize),
                showLatin: showLatin,
                ink: NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.14, alpha: 1),
                paper: NSColor(calibratedRed: 0.97, green: 0.96, blue: 0.92, alpha: 1),
                muted: NSColor(calibratedRed: 0.40, green: 0.42, blue: 0.46, alpha: 1)
            )
        }
        return InterlacRenderOptions(
            glyphSize: CGFloat(glyphSize),
            showLatin: showLatin
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 236)

            VStack(spacing: 0) {
                header
                Divider().overlay(Theme.border)
                mainPanels
                Divider().overlay(Theme.border)
                alphabetStrip
                Divider().overlay(Theme.border)
                footer
            }
        }
        .background(Theme.bg)
        .overlay {
            if dropTargeted {
                dropOverlay
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: input) { _ in recompute() }
        .onAppear {
            input = sample
            recompute()
            inputFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacCopy)) { _ in copyKey() }
        .onReceive(NotificationCenter.default.publisher(for: .interlacCopyImage)) { _ in copyImage() }
        .onReceive(NotificationCenter.default.publisher(for: .interlacCopyText)) { _ in copyPlainText() }
        .onReceive(NotificationCenter.default.publisher(for: .interlacCopyRTF)) { _ in copyFormatted() }
        .onReceive(NotificationCenter.default.publisher(for: .interlacClear)) { _ in
            input = ""
            document = InterlacDocument(source: "", tokens: [])
            importedName = nil
            statusMessage = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacSample)) { _ in
            input = sample
            importedName = nil
            statusMessage = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacExport)) { note in
            if let format = note.object as? ExportFormat {
                exportFormat = format
            }
            exportNow()
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacChart)) { _ in
            exportChart()
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacImport)) { _ in
            importFromPanel()
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacImportURL)) { note in
            if let url = note.object as? URL {
                applyImport(url)
            } else if let path = note.object as? String {
                applyImport(URL(fileURLWithPath: path))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacInstallFont)) { _ in
            installFont()
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacExportFont)) { _ in
            exportFont()
        }
        .onReceive(NotificationCenter.default.publisher(for: .interlacDropTargeted)) { note in
            dropTargeted = (note.object as? NSNumber)?.boolValue ?? false
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("INTERLAC")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(Theme.gold)
                    Text("United Planets cipher")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 8)

                groupLabel("DISPLAY")
                toggleRow("Latin captions", subtitle: "Letter under each glyph", isOn: $showLatin)
                toggleRow("Light plate", subtitle: "Ink on pale paper", isOn: $lightPaper)

                groupLabel("GLYPH SIZE")
                VStack(alignment: .leading, spacing: 4) {
                    Slider(value: $glyphSize, in: 28...72, step: 2)
                        .tint(Theme.gold)
                    Text("\(Int(glyphSize)) pt")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.muted)
                }

                groupLabel("IMPORT")
                Button {
                    importFromPanel()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 14)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Text file…")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Drop a file anywhere, or ⌘O")
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.elevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Theme.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("Import a text file — drop it on the window, or ⌘O")

                groupLabel("FONT")
                Text(InterlacFont.installedStatus())
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.cyan)
                    .fixedSize(horizontal: false, vertical: true)
                fontButton("Install Fonts", subtitle: "Puts TTFs in Font Book + Desktop", icon: "textformat") {
                    installFont()
                }
                fontButton("Export Fonts…", subtitle: "TTF + OTF copies", icon: "folder.badge.plus") {
                    exportFont()
                }

                groupLabel("EXPORT")
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(ExportFormat.allCases) { format in
                        Button {
                            exportFormat = format
                            exportNow()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: format.iconName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 14)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(format.rawValue)
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(format.helpText)
                                        .font(.system(size: 9))
                                        .foregroundStyle(Theme.muted)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.elevated)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Theme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(input.isEmpty)
                    }
                }

                accuracyNote

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Button("Sample") {
                        input = sample
                        importedName = nil
                        statusMessage = nil
                    }
                    .buttonStyle(InterlacButtonStyle(kind: .secondary))

                    Button("Clear") {
                        input = ""
                        document = InterlacDocument(source: "", tokens: [])
                        importedName = nil
                        statusMessage = nil
                    }
                    .buttonStyle(InterlacButtonStyle(kind: .secondary))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.panel)
    }

    private var accuracyNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("SOURCE")
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
            Text("1:1 cipher from Legion of Super-Heroes vol. 2 #311 and Who’s Who in the Legion #1. Capitals add a leading bar. 6 is drawn as 4+1 and 7 as 4+2 — a canonical flaw, not a bug.")
                .font(.system(size: 10))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.elevated)
        )
    }

    private func toggleRow(_ title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.muted)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(Theme.gold)
    }

    private func fontButton(_ title: String, subtitle: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.elevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func groupLabel(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 9, weight: .bold))
            .tracking(0.9)
            .foregroundStyle(Theme.muted)
    }

    // MARK: Header / footer

    private var header: some View {
        HStack {
            Text("English")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.muted)
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.gold)
            Text("Interlac")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.goldBright)

            Spacer()

            Text("UP CIPHER")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.bg)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.gold, in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var footer: some View {
        HStack {
            Text(statusLine)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(copiedFlash || copiedTextFlash || statusMessage != nil ? Theme.goldBright : Theme.muted)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Button {
                importFromPanel()
            } label: {
                Label("Import", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(InterlacButtonStyle(kind: .secondary))
            .help("Import a text file — drop it on the window, or ⌘O")

            Button {
                copyFormatted()
            } label: {
                Label("Paste Unicode Font", systemImage: "doc.richtext")
            }
            .buttonStyle(InterlacButtonStyle(kind: .secondary))
            .disabled(document.tokens.isEmpty)
            .help("Copy English as Interlac Unicode (ʔ ⊤ Ǝ look) — paste into Pages")

            Button {
                copyPlainText()
            } label: {
                Label(copiedTextFlash ? "Copied" : "Copy Text", systemImage: copiedTextFlash ? "checkmark" : "doc.plaintext")
            }
            .buttonStyle(InterlacButtonStyle(kind: .secondary))
            .disabled(document.tokens.isEmpty)
            .help("Copy Interlac as plain text (⌘⇧T)")

            Button {
                copyImage()
            } label: {
                Label(copiedFlash ? "Copied" : "Copy Image", systemImage: copiedFlash ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(InterlacButtonStyle(kind: .secondary))
            .disabled(document.tokens.isEmpty)
            .help("Copy Interlac as an image (⌘⇧C)")

            Button {
                exportNow()
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(InterlacButtonStyle(kind: .primary))
            .keyboardShortcut("e", modifiers: [.command])
            .disabled(input.isEmpty)
            .help("Export (\(exportFormat.rawValue)) — ⌘E")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var statusLine: String {
        if copiedFlash { return "Interlac image copied" }
        if copiedTextFlash { return "Interlac text copied" }
        if let statusMessage { return statusMessage }
        let g = document.glyphCount
        let lines = max(document.lines.count, input.isEmpty ? 0 : 1)
        return "\(g) glyph(s) · \(lines) line(s) · v\(appVersion)"
    }

    // MARK: Panels

    private var mainPanels: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(importedName == nil ? "INPUT (ENGLISH)" : "INPUT · \(importedName!.uppercased())")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if dropTargeted {
                        Text("DROP TO IMPORT")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Theme.gold)
                    }
                }

                TextEditor(text: $input)
                    .font(.system(size: 15, weight: .regular, design: .serif))
                    .foregroundStyle(Theme.text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.elevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(dropTargeted ? Theme.gold : Theme.border, lineWidth: dropTargeted ? 2 : 1)
                    )
                    .focused($inputFocused)
                    .onDrop(of: InterlacImporter.dropTypes, isTargeted: $dropTargeted) { providers in
                        InterlacImporter.readDropped(providers) { result in
                            applyImportResult(result)
                        }
                        return true
                    }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 8) {
                Text("OUTPUT (INTERLAC)")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(Theme.muted)

                GeometryReader { geo in
                    ScrollView {
                        InterlacCanvas(
                            document: document,
                            options: renderOptions,
                            maxWidth: max(geo.size.width - 8, 80)
                        )
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                }
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(lightPaper ? Color(red: 0.97, green: 0.96, blue: 0.92) : Theme.elevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.gold.opacity(0.35), lineWidth: 1)
                )
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var alphabetStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ALPHABET — CLICK TO INSERT")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(Theme.muted)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890"), id: \.self) { ch in
                        Button {
                            insert(ch)
                        } label: {
                            VStack(spacing: 2) {
                                InterlacGlyphView(character: ch, size: 28, ink: NSColor(calibratedRed: 0.93, green: 0.84, blue: 0.48, alpha: 1))
                                    .frame(width: ch.isNumber ? 28 : 36, height: 28)
                                Text(String(ch))
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Theme.muted)
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Theme.elevated)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Theme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Insert \(String(ch))")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.panel)
    }

    // MARK: Actions

    private func recompute() {
        document = InterlacEngine.convert(input)
    }

    private func insert(_ ch: Character) {
        input.append(ch)
    }

    private var dropOverlay: some View {
        ZStack {
            Theme.bg.opacity(0.55)
            VStack(spacing: 10) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.gold)
                Text("Drop to import")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.goldBright)
                Text("Text, Markdown, RTF, or HTML")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.gold, lineWidth: 2)
            )
        }
        .padding(10)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.gold, lineWidth: 2)
        )
    }

    private func importFromPanel() {
        guard let url = InterlacImporter.pickFile() else { return }
        applyImport(url)
    }

    private func applyImport(_ url: URL) {
        do {
            applyImportResult(.success(try InterlacImporter.read(url: url)))
        } catch let error as ImportError {
            applyImportResult(.failure(error))
        } catch {
            applyImportResult(.failure(.unreadable(url.lastPathComponent)))
        }
    }

    private func applyImportResult(_ result: Result<ImportedText, ImportError>) {
        switch result {
        case .success(let imported):
            input = imported.text
            importedName = imported.filename
            var note = "Imported \(imported.filename) · \(imported.encodingName)"
            if imported.decodedFromInterlac {
                note += " · Interlac → English"
            }
            if imported.truncated {
                note += " · truncated to \(InterlacImporter.maxCharacters) characters"
            }
            flash(note)
        case .failure(.cancelled):
            break
        case .failure(let error):
            flash(error.localizedDescription)
        }
    }

    private func copyKey() {
        guard !input.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(input, forType: .string)
        flash("English key copied")
    }

    private func copyImage() {
        guard !document.tokens.isEmpty else { return }
        InterlacExporter.copyImage(document: document, options: renderOptions)
        copiedFlash = true
        copiedTextFlash = false
        statusMessage = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            copiedFlash = false
        }
    }

    private func copyFormatted() {
        guard !document.tokens.isEmpty else { return }
        InterlacExporter.copyRTF(document: document, unicodeLook: true)
        flash("Copied Interlac Unicode — paste into Pages (⌘V)")
    }

    private func copyPlainText() {
        guard !document.tokens.isEmpty else { return }
        InterlacExporter.copyPlainText(document: document)
        copiedTextFlash = true
        copiedFlash = false
        statusMessage = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            copiedTextFlash = false
        }
    }

    private func exportNow() {
        guard !input.isEmpty else {
            statusMessage = "Nothing to export"
            return
        }
        if let message = InterlacExporter.export(
            document: document,
            options: renderOptions,
            format: exportFormat
        ) {
            flash(message)
        }
    }

    private func exportChart() {
        let img = InterlacRenderer.chartImage(scale: 3)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "interlac-alphabet.png"
        panel.title = "Export Alphabet Chart"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            do {
                try png.write(to: url)
                flash("Chart → \(url.lastPathComponent)")
            } catch {
                flash("Chart export failed")
            }
        }
    }

    private func installFont() {
        do {
            flash(try InterlacFont.install())
        } catch {
            flash(error.localizedDescription)
        }
    }

    private func exportFont() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Export Interlac Font"
        panel.message = "Choose a folder for Interlac and Interlac Unicode (TTF + OTF)"
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let dir = panel.url else { return }
        do {
            let urls = try InterlacFont.export(to: dir)
            flash("Font → \(urls.map(\.lastPathComponent).joined(separator: ", "))")
        } catch {
            flash(error.localizedDescription)
        }
    }

    private func flash(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            if statusMessage == message { statusMessage = nil }
        }
    }
}

// MARK: - Canvas

struct InterlacCanvas: View {
    let document: InterlacDocument
    let options: InterlacRenderOptions
    let maxWidth: CGFloat

    var body: some View {
        let size = InterlacRenderer.measuredSize(document: document, options: options, maxWidth: maxWidth)
        InterlacNSView(document: document, options: options, maxWidth: maxWidth)
            .frame(width: size.width, height: size.height)
    }
}

struct InterlacNSView: NSViewRepresentable {
    let document: InterlacDocument
    let options: InterlacRenderOptions
    let maxWidth: CGFloat

    func makeNSView(context: Context) -> GlyphView {
        let v = GlyphView()
        v.document = document
        v.options = options
        v.maxWidth = maxWidth
        return v
    }

    func updateNSView(_ nsView: GlyphView, context: Context) {
        nsView.document = document
        nsView.options = options
        nsView.maxWidth = maxWidth
        nsView.needsDisplay = true
    }

    final class GlyphView: NSView {
        var document = InterlacDocument(source: "", tokens: [])
        var options = InterlacRenderOptions()
        var maxWidth: CGFloat = 400

        override var isFlipped: Bool { true }

        override func draw(_ dirtyRect: NSRect) {
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            InterlacRenderer.draw(
                document: document,
                options: options,
                in: ctx,
                bounds: bounds
            )
        }
    }
}

struct InterlacGlyphView: NSViewRepresentable {
    let character: Character
    var size: CGFloat = 28
    var ink: NSColor = .white

    func makeNSView(context: Context) -> SingleGlyphView {
        let v = SingleGlyphView()
        v.character = character
        v.ink = ink
        return v
    }

    func updateNSView(_ nsView: SingleGlyphView, context: Context) {
        nsView.character = character
        nsView.ink = ink
        nsView.needsDisplay = true
    }

    final class SingleGlyphView: NSView {
        var character: Character = "A"
        var ink: NSColor = .white
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            ctx.setStrokeColor(ink.cgColor)
            let inset = bounds.insetBy(dx: 1, dy: 1)
            InterlacAlphabet.addGlyph(for: character, in: inset, to: ctx)
        }
    }
}
