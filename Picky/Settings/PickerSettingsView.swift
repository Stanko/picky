import SwiftUI

struct PickerSettingsView: View {
    @AppStorage(Prefs.Key.pickerSize) private var pickerSize = Prefs.defaultPickerSize
    @AppStorage(Prefs.Key.zoom) private var zoom = Prefs.defaultZoom
    @AppStorage(Prefs.Key.colorProfile) private var profile = Prefs.defaultProfile
    @AppStorage(Prefs.Key.colorFormat) private var format = Prefs.defaultFormat

    var body: some View {
        VStack(spacing: 0) {
            form
            // Flush to the window edges at the bottom.
            PickerPreview(diameter: pickerSize, zoom: zoom, format: format, profile: profile)
                .frame(width: PickerPreview.size.width, height: PickerPreview.size.height)
        }
    }

    private var form: some View {
        Form {
            Section {
                SliderRow(title: "Size", value: $pickerSize, range: Prefs.pickerSizeRange, step: 10, unit: "px")
                SliderRow(title: "Zoom", value: $zoom, range: Prefs.zoomRange, step: 1, unit: "px / pixel")
            }

            Section {
                Picker("Profile", selection: $profile) {
                    ForEach(ColorProfile.allCases) { Text($0.title).tag($0) }
                }
                Picker("Format", selection: $format) {
                    ForEach(ColorFormat.allCases) { Text($0.title).tag($0) }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: SettingsRootView.width)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 12) {
                // Continuous slider snapped manually: `step:` draws tick marks.
                Slider(
                    value: Binding(
                        get: { value },
                        set: { value = ($0 / step).rounded() * step }
                    ), in: range)
                Text("\(Int(value)) \(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 80, alignment: .trailing)
            }
        }
    }
}
