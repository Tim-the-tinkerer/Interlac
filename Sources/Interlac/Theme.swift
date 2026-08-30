import SwiftUI

enum Theme {
    static let bg = Color(red: 0.055, green: 0.08, blue: 0.125)
    static let panel = Color(red: 0.08, green: 0.115, blue: 0.175)
    static let elevated = Color(red: 0.11, green: 0.155, blue: 0.23)
    static let border = Color(red: 0.20, green: 0.30, blue: 0.42)
    static let text = Color(red: 0.91, green: 0.93, blue: 0.96)
    static let muted = Color(red: 0.55, green: 0.63, blue: 0.74)
    static let gold = Color(red: 0.88, green: 0.72, blue: 0.32)
    static let goldBright = Color(red: 0.96, green: 0.84, blue: 0.48)
    static let cyan = Color(red: 0.48, green: 0.78, blue: 0.88)
    static let paper = Color(red: 0.06, green: 0.09, blue: 0.14)
}

struct InterlacButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind: Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(kind == .primary ? Theme.bg : Theme.text)
            .background(
                Capsule()
                    .fill(kind == .primary ? Theme.gold : Theme.elevated)
                    .opacity(configuration.isPressed ? 0.75 : 1)
            )
            .overlay(
                Capsule()
                    .stroke(kind == .primary ? Theme.goldBright : Theme.border, lineWidth: 1)
            )
    }
}

extension Notification.Name {
    static let interlacCopy = Notification.Name("interlac.copy")
    static let interlacCopyImage = Notification.Name("interlac.copyImage")
    static let interlacCopyText = Notification.Name("interlac.copyText")
    static let interlacCopyRTF = Notification.Name("interlac.copyRTF")
    static let interlacClear = Notification.Name("interlac.clear")
    static let interlacSample = Notification.Name("interlac.sample")
    static let interlacExport = Notification.Name("interlac.export")
    static let interlacChart = Notification.Name("interlac.chart")
    static let interlacImport = Notification.Name("interlac.import")
    /// `object` is a file URL (Finder / dropped on the app icon or window).
    static let interlacImportURL = Notification.Name("interlac.importURL")
    /// `object` is an `NSNumber` bool — a file is held over the window.
    static let interlacDropTargeted = Notification.Name("interlac.dropTargeted")
    static let interlacInstallFont = Notification.Name("interlac.installFont")
    static let interlacExportFont = Notification.Name("interlac.exportFont")
}
