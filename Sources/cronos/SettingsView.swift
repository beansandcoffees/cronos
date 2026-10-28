import SwiftUI

/// The single Appearance section of the Settings window: one compact form
/// with a color picker, two sliders, and the date/time format controls.
/// Every control writes through to `AppearanceSettings`, so the clock reacts
/// immediately and persistence happens automatically.
struct SettingsView: View {

    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        Form {
            Section("Appearance") {
                LabeledContent("Text Color") {
                    ColorPicker("", selection: $settings.textColor, supportsOpacity: false)
                        .labelsHidden()
                }

                LabeledContent("Font Size") {
                    HStack {
                        Slider(
                            value: $settings.fontSize,
                            in: AppearanceSettings.fontSizeRange,
                            step: 1
                        )
                        Text("\(Int(settings.fontSize)) pt")
                            .monospacedDigit()
                            .frame(width: 48, alignment: .trailing)
                    }
                }

                Toggle("Show Date", isOn: $settings.showDate)

                LabeledContent("Spacing") {
                    HStack {
                        Slider(
                            value: $settings.spacing,
                            in: AppearanceSettings.spacingRange,
                            step: 1
                        )
                        .disabled(!settings.showDate)
                        Text("\(Int(settings.spacing)) pt")
                            .monospacedDigit()
                            .frame(width: 48, alignment: .trailing)
                    }
                }

                LabeledContent("Date Format") {
                    Picker("", selection: $settings.dateFormat) {
                        ForEach(DateFormatStyle.allCases) { style in
                            Text(style.label).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                    .disabled(!settings.showDate)
                }

                LabeledContent("Time Format") {
                    Picker("", selection: $settings.is24Hour) {
                        Text("24-hour").tag(true)
                        Text("12-hour AM/PM").tag(false)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 460)
        .onAppear {
            // Formatters cache their style; rebuild on open in case the
            // system locale changed while the app was running.
            settings.invalidateFormatters()
        }
    }
}
