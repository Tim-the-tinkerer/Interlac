import AppKit

/// Window content wrapper: accepts Finder files, but never sits on top of
/// SwiftUI controls. `NSTextView` is told to ignore file URLs so the editor
/// cannot swallow a drop — the file bubbles up to this view instead.
final class FileDropRootView: NSView {
    private let hostingView: NSView

    init(hostingView: NSView) {
        self.hostingView = hostingView
        super.init(frame: .zero)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        registerForDraggedTypes(InterlacImporter.filePasteboardTypes)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        Self.blockFileDropOnTextViews(in: self)
    }

    /// Keep string/RTF drops on the editor; let file URLs rise to this view.
    static func blockFileDropOnTextViews(in view: NSView) {
        if let text = view as? NSTextView {
            text.unregisterDraggedTypes()
            text.registerForDraggedTypes([.string, .rtf, .rtfd, .html, .tabularText])
        }
        for child in view.subviews {
            blockFileDropOnTextViews(in: child)
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        updateTarget(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        updateTarget(sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        setTargeted(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !InterlacImporter.fileURLs(from: sender.draggingPasteboard).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        setTargeted(false)
        guard let url = InterlacImporter.fileURLs(from: sender.draggingPasteboard).first else {
            return false
        }
        NotificationCenter.default.post(name: .interlacImportURL, object: url)
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        setTargeted(false)
    }

    private func updateTarget(_ sender: NSDraggingInfo) -> NSDragOperation {
        let ok = !InterlacImporter.fileURLs(from: sender.draggingPasteboard).isEmpty
        setTargeted(ok)
        return ok ? .copy : []
    }

    private func setTargeted(_ on: Bool) {
        NotificationCenter.default.post(name: .interlacDropTargeted, object: NSNumber(value: on))
    }
}
