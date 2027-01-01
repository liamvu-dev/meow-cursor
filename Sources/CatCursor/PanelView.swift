import SwiftUI

/// The whole settings UI: size, click marker, a few toggles,
/// language, launch at login, pause, and buttons to preview moves.
/// (Cat picker, shape sliders, coat painting, photo cats and
/// import/export were removed; there is one black cat.)
struct PanelView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var startup: Startup
    let play: (Mode) -> Void
    static let size = CGSize(width: 420, height: 560)

    var body: some View {
        Form {
            Section(tr("panel.size")) {
                HStack {
                    Slider(value: $settings.scale, in: Settings.scaleRange)
                    Text("\(Int((settings.scale / Settings.defaultScale * 100).rounded()))%")
                        .monospacedDigit().frame(width: 52, alignment: .trailing)
                }
            }
            Section(tr("marker")) {
                Picker(tr("marker"), selection: $settings.marker) {
                    ForEach(MarkerStyle.allCases, id: \.self) { m in
                        Text(tr("marker.\(m.rawValue)")).tag(m)
                    }
                }.pickerStyle(.segmented).labelsHidden()
            }
            Section {
                Toggle(tr("effects"), isOn: $settings.effects)
                Toggle(tr("rest"), isOn: $settings.rest)
                Toggle(tr("capture"), isOn: $settings.capture)
                Toggle(tr("startup"), isOn: Binding(get: { startup.on }, set: { startup.set($0) }))
                if let trouble = startup.trouble {
                    Text(trouble.text).font(.caption).foregroundStyle(.red)
                }
            }
            Section(tr("language")) {
                Picker(tr("language"), selection: $settings.language) {
                    Text(tr("language.system", Language.system.name)).tag(Language?.none)
                    ForEach(Language.allCases) { l in Text(l.name).tag(Language?.some(l)) }
                }.labelsHidden()
            }
            Section(tr("panel.moves")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 8) {
                    ForEach([Mode.pawL, .pawR, .both, .drag, .roll, .meow, .purr, .dizzy, .load], id: \.self) { m in
                        Button(tr("action.\(m.rawValue)")) { play(m) }
                    }
                }
            }
            Section {
                Button(settings.paused ? tr("resume") : tr("pause")) { settings.paused.toggle() }
                Button(tr("menu.quit")) { NSApplication.shared.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: PanelView.size.width, height: PanelView.size.height)
    }
}
