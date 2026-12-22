import AppKit
import SwiftUI

final class AppModel: ObservableObject {
    @Published var autoSwitch: Bool {
        didSet { Prefs.autoSwitchLayout = autoSwitch }
    }

    private let mapper = KeyboardMapper.current()

    init() {
        autoSwitch = Prefs.autoSwitchLayout
    }

    var layoutDescription: String {
        mapper.isDetected
            ? "لوحة المفاتيح العربية المكتشفة: \(mapper.arabicName)"
            : "لم تُكتشف لوحة عربية مفعّلة؛ يُستخدم ترتيب لوحة ماك العربية الافتراضي."
    }

    func preview(_ text: String) -> String {
        mapper.autoConvert(text).0
    }

    func openShortcutSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts") {
            NSWorkspace.shared.open(url)
        }
    }
}

struct MainView: View {
    @ObservedObject var model: AppModel
    @State private var sample = "hgsghl ugd;l"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("صواب سواب").font(.title2).bold()
                    Text("أعِد نصّك إلى لغته الصحيحة بضغطة واحدة، في أي برنامج.")
                        .foregroundColor(.secondary)
                }
            }

            GroupBox(label: Text("طريقة الاستخدام")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("١. حدّد النص الذي كُتب بلغة غير مقصودة.")
                    HStack(spacing: 8) {
                        Text("٢. اضغط الاختصار:")
                        Text("⌘ ⇧ K")
                            .font(.system(.body, design: .monospaced).bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.15)))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    Text("أو: انقر بزر الفأرة الأيمن، ثم «الخدمات»، ثم «صواب سواب».")
                        .foregroundColor(.secondary)
                    Text("لتغيير الاختصار: إعدادات لوحة المفاتيح ← الاختصارات ← الخدمات ← النصوص ← «صواب سواب».")
                        .fixedSize(horizontal: false, vertical: true)
                    Button("تغيير الاختصار") { model.openShortcutSettings() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            GroupBox(label: Text("جرّب هنا")) {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("اكتب نصًّا", text: $sample)
                    Text(model.preview(sample))
                        .font(.title3)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }

            Toggle("تبديل لغة لوحة المفاتيح تلقائيًا بعد التحويل", isOn: $model.autoSwitch)

            VStack(alignment: .leading, spacing: 4) {
                Text(model.layoutDescription)
                Text("يعمل صواب سواب على جهازك فقط، ولا يتصل بالإنترنت، ولا يحفظ أي نص.")
            }
            .font(.footnote)
            .foregroundColor(.secondary)
        }
        .padding(22)
        .frame(width: 480)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
