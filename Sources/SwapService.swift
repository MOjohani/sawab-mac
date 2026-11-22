import AppKit

/// The macOS Service «صواب سواب». macOS hands us the selected text and replaces it with what we return,
/// so the app needs no keyboard-monitoring or Accessibility permission.
final class SwapService: NSObject {
    @objc func convertText(_ pboard: NSPasteboard,
                           userData: String?,
                           error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let text = pboard.string(forType: .string), !text.isEmpty else {
            error.pointee = "لا يوجد نص محدد."
            return
        }

        let mapper = KeyboardMapper.current()
        let (result, direction) = mapper.autoConvert(text)

        pboard.clearContents()
        pboard.setString(result, forType: .string)

        if Prefs.autoSwitchLayout {
            mapper.selectLayout(for: direction)
        }
    }
}

enum Prefs {
    static let autoSwitchKey = "autoSwitchLayout"

    static var autoSwitchLayout: Bool {
        get { UserDefaults.standard.object(forKey: autoSwitchKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoSwitchKey) }
    }
}
