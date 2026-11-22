import Carbon
import Foundation

enum Direction {
    case none, toArabic, toEnglish
}

/// Builds the English ⇄ Arabic key mapping from the keyboard layouts the user actually has enabled,
/// by asking macOS what each physical key types in each layout. Falls back to the default
/// Mac Arabic layout if no Arabic layout is enabled.
struct KeyboardMapper {
    let enToAr: [Unicode.Scalar: String]
    let arToEn: [Unicode.Scalar: Unicode.Scalar]
    let arabicSource: TISInputSource?
    let englishSource: TISInputSource?
    let arabicName: String
    let isDetected: Bool

    // MARK: - Conversion

    func detect(_ text: String) -> Direction {
        var arabic = 0, latin = 0, mappable = 0
        for s in text.unicodeScalars {
            if (0x0600...0x06FF).contains(s.value) { arabic += 1 }
            else if (0x41...0x5A).contains(s.value) || (0x61...0x7A).contains(s.value) { latin += 1 }
            if enToAr[s] != nil { mappable += 1 }
        }
        if arabic > latin { return .toEnglish }
        if latin > 0 || mappable > 0 { return .toArabic }
        return .none
    }

    func convert(_ text: String, _ direction: Direction) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for s in text.unicodeScalars {
            switch direction {
            case .toArabic:
                if let ar = enToAr[s] { out += ar } else { out.unicodeScalars.append(s) }
            case .toEnglish:
                if let en = arToEn[s] { out.unicodeScalars.append(en) } else { out.unicodeScalars.append(s) }
            case .none:
                out.unicodeScalars.append(s)
            }
        }
        return out
    }

    func autoConvert(_ text: String) -> (String, Direction) {
        let direction = detect(text)
        return (convert(text, direction), direction)
    }

    /// Switches the active keyboard to the language the text was converted into.
    func selectLayout(for direction: Direction) {
        switch direction {
        case .toArabic:
            if let source = arabicSource { TISSelectInputSource(source) }
        case .toEnglish:
            if let source = englishSource { TISSelectInputSource(source) }
        case .none:
            break
        }
    }

    // MARK: - Building the map

    static func current() -> KeyboardMapper {
        let layouts = enabledLayouts()
        let arabic = layouts.first { languages(of: $0).contains { $0.hasPrefix("ar") } }
        let english = layouts.first { languages(of: $0).contains { $0.hasPrefix("en") } }
            ?? TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()

        if let arabic = arabic, let english = english,
           let arData = layoutData(of: arabic), let enData = layoutData(of: english) {
            var enToAr: [Unicode.Scalar: String] = [:]
            var arToEn: [Unicode.Scalar: Unicode.Scalar] = [:]

            for keyCode in UInt16(0)..<UInt16(128) {
                for shift in [false, true] {
                    guard let en = translate(enData, keyCode: keyCode, shift: shift),
                          let ar = translate(arData, keyCode: keyCode, shift: shift),
                          en.unicodeScalars.count == 1,
                          let enScalar = en.unicodeScalars.first,
                          enScalar.value >= 0x21, enScalar.value <= 0x7E,           // printable ASCII
                          !(0x30...0x39).contains(enScalar.value),                   // keep digits as they are
                          !ar.isEmpty, ar != en,
                          ar.unicodeScalars.allSatisfy({ $0.value >= 0x21 })
                    else { continue }

                    if enToAr[enScalar] == nil { enToAr[enScalar] = ar }
                    if ar.unicodeScalars.count == 1, let arScalar = ar.unicodeScalars.first,
                       arScalar.value > 0x7F, arToEn[arScalar] == nil {
                        arToEn[arScalar] = enScalar
                    }
                }
            }

            if enToAr.count >= 20 {
                return KeyboardMapper(enToAr: enToAr, arToEn: arToEn,
                                      arabicSource: arabic, englishSource: english,
                                      arabicName: localizedName(of: arabic), isDetected: true)
            }
        }

        return fallback(arabicSource: arabic, englishSource: english)
    }

    /// Default Mac «Arabic» layout, used only when no Arabic layout is enabled.
    private static func fallback(arabicSource: TISInputSource?, englishSource: TISInputSource?) -> KeyboardMapper {
        let pairs: [(String, String)] = [
            ("q", "ض"), ("w", "ص"), ("e", "ث"), ("r", "ق"), ("t", "ف"), ("y", "غ"), ("u", "ع"), ("i", "ه"),
            ("o", "خ"), ("p", "ح"), ("[", "ج"), ("]", "ة"), ("a", "ش"), ("s", "س"), ("d", "ي"), ("f", "ب"),
            ("g", "ل"), ("h", "ا"), ("j", "ت"), ("k", "ن"), ("l", "م"), (";", "ك"), ("'", "؛"),
            ("z", "ظ"), ("x", "ط"), ("c", "ذ"), ("v", "د"), ("b", "ز"), ("n", "ر"), ("m", "و"), (",", "،"),
            ("H", "آ"), ("D", "ى"), ("J", "ـ"), ("C", "ئ"), ("V", "ء"), ("B", "أ"), ("N", "إ"), ("M", "ؤ"), ("?", "؟")
        ]
        var enToAr: [Unicode.Scalar: String] = [:]
        var arToEn: [Unicode.Scalar: Unicode.Scalar] = [:]
        for (en, ar) in pairs {
            guard let e = en.unicodeScalars.first else { continue }
            enToAr[e] = ar
            if let a = ar.unicodeScalars.first, ar.unicodeScalars.count == 1 { arToEn[a] = e }
        }
        return KeyboardMapper(enToAr: enToAr, arToEn: arToEn,
                              arabicSource: arabicSource, englishSource: englishSource,
                              arabicName: "Arabic", isDetected: false)
    }

    // MARK: - Text Input Sources helpers

    private static func enabledLayouts() -> [TISInputSource] {
        let filter = [kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() else { return [] }
        return (list as NSArray) as? [TISInputSource] ?? []
    }

    private static func languages(of source: TISInputSource) -> [String] {
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { return [] }
        let array = Unmanaged<CFArray>.fromOpaque(ptr).takeUnretainedValue()
        return (array as NSArray) as? [String] ?? []
    }

    private static func localizedName(of source: TISInputSource) -> String {
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) else { return "Arabic" }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    private static func layoutData(of source: TISInputSource) -> CFData? {
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        return Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue()
    }

    private static func translate(_ data: CFData, keyCode: UInt16, shift: Bool) -> String? {
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        return bytes.withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { layout -> String? in
            var deadKeyState: UInt32 = 0
            var length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let modifiers: UInt32 = shift ? (UInt32(shiftKey) >> 8) & 0xFF : 0
            let status = UCKeyTranslate(layout,
                                        keyCode,
                                        UInt16(kUCKeyActionDown),
                                        modifiers,
                                        UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                        &deadKeyState,
                                        chars.count,
                                        &length,
                                        &chars)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: chars, count: length)
        }
    }
}
