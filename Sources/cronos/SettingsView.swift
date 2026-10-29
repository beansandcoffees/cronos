import SwiftUI

/// The Settings window content, organized into three sections:
///
/// - **Clock Style** — the clock face.
/// - **Cards** (Flip only) — card appearance, custom card color, border
///   color, and card spacing.
/// - **Time** — time typography (family, weight, size), digital-only letter
///   spacing, time color, time format, the optional seconds display, and
///   the one-time "Apply to Date" action.
/// - **Date** — date visibility and typography, date letter spacing, date
///   color, date format, distance from the time, and the one-time
///   "Apply to Time" action.
///
/// Every control writes through to `AppearanceSettings`, so the clock
/// reacts immediately and persistence happens automatically.
struct SettingsView: View {

    @ObservedObject var settings: AppearanceSettings

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Form {
            Section("Clock Style") {
                LabeledContent("Style") {
                    Picker("", selection: $settings.clockStyle) {
                        ForEach(ClockStyle.allCases) { style in
                            Text(style.label).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }

            if settings.clockStyle == .flip {
                Section("Cards") {
                    LabeledContent("Card Appearance") {
                        Picker("", selection: $settings.flipCardTheme) {
                            ForEach(FlipCardTheme.allCases) { theme in
                                Text(theme.label).tag(theme)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .fixedSize()
                    }

                    if settings.flipCardTheme == .custom {
                        LabeledContent("Card Color") {
                            ColorPicker("", selection: $settings.flipCustomCardColor, supportsOpacity: false)
                                .labelsHidden()
                        }
                    }

                    LabeledContent("Border Color") {
                        ColorPicker(
                            "",
                            selection: Binding(
                                get: { settings.effectiveCardBorderColor(colorScheme: colorScheme) },
                                set: { settings.flipCardBorderColor = $0 }
                            ),
                            supportsOpacity: false
                        )
                        .labelsHidden()
                    }

                    LabeledContent("Card Spacing") {
                        sizeSlider(
                            value: $settings.flipCardSpacing,
                            in: AppearanceSettings.flipCardSpacingRange,
                            format: "%.0f pt"
                        )
                    }
                }
            }

            Section("Time") {
                LabeledContent("Font Family") {
                    familyPicker(selection: $settings.timeFontFamily)
                }

                LabeledContent("Font Weight") {
                    weightPicker(selection: $settings.timeFontWeight, family: settings.timeFontFamily)
                }

                LabeledContent("Font Size") {
                    sizeSlider(
                        value: $settings.timeFontSize,
                        in: AppearanceSettings.timeFontSizeRange
                    )
                }

                if settings.clockStyle == .digital {
                    LabeledContent("Letter Spacing") {
                        sizeSlider(
                            value: $settings.letterSpacing,
                            in: AppearanceSettings.letterSpacingRange,
                            step: 0.5,
                            format: "%+.1f pt"
                        )
                    }
                }

                LabeledContent("Time Color") {
                    ColorPicker("", selection: $settings.timeColor, supportsOpacity: false)
                        .labelsHidden()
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

                LabeledContent("Show Seconds") {
                    Toggle("", isOn: $settings.showSeconds)
                        .labelsHidden()
                }

                LabeledContent("Apply to Date") {
                    Button("Copy Time Font to Date") {
                        settings.applyTimeFontToDate()
                    }
                    .help("One-time action: copy the time font family and weight to the date.")
                }
            }

            Section("Date") {
                Toggle("Show Date", isOn: $settings.showDate)

                LabeledContent("Font Family") {
                    familyPicker(selection: $settings.dateFontFamily)
                        .disabled(!settings.showDate)
                }

                LabeledContent("Font Weight") {
                    weightPicker(selection: $settings.dateFontWeight, family: settings.dateFontFamily)
                        .disabled(!settings.showDate)
                }

                LabeledContent("Font Size") {
                    sizeSlider(
                        value: $settings.dateFontSize,
                        in: AppearanceSettings.dateFontSizeRange
                    )
                    .disabled(!settings.showDate)
                }

                LabeledContent("Letter Spacing") {
                    sizeSlider(
                        value: $settings.dateLetterSpacing,
                        in: AppearanceSettings.dateLetterSpacingRange,
                        step: 0.5,
                        format: "%+.1f pt"
                    )
                    .disabled(!settings.showDate)
                }

                LabeledContent("Date Color") {
                    ColorPicker("", selection: $settings.dateColor, supportsOpacity: false)
                        .labelsHidden()
                        .disabled(!settings.showDate)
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

                LabeledContent("Distance from Time") {
                    sizeSlider(
                        value: $settings.spacing,
                        in: AppearanceSettings.spacingRange,
                        format: "%.0f pt"
                    )
                    .disabled(!settings.showDate)
                }

                LabeledContent("Apply to Time") {
                    Button("Copy Date Font to Time") {
                        settings.applyDateFontToTime()
                    }
                    .disabled(!settings.showDate)
                    .help("One-time action: copy the date font family and weight to the time.")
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

    /// Family picker listing only the faces actually installed on this Mac.
    private func familyPicker(selection: Binding<ClockFontFamily>) -> some View {
        Picker("", selection: selection) {
            ForEach(ClockFontFamily.availableFamilies) { family in
                Text(family.label).tag(family)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// Weight picker listing only the weights the family actually provides.
    private func weightPicker(
        selection: Binding<ClockFontWeight>,
        family: ClockFontFamily
    ) -> some View {
        Picker("", selection: selection) {
            ForEach(family.supportedWeights) { weight in
                Text(weight.label).tag(weight)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// A slider with a right-aligned value label. `format` controls the
    /// label's number formatting (letter spacing shows a sign and one
    /// decimal, sizes are shown without decimals).
    private func sizeSlider(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1,
        format: String = "%.0f pt"
    ) -> some View {
        HStack {
            Slider(value: value, in: range, step: step)
            Text(String(format: format, value.wrappedValue))
                .monospacedDigit()
                .frame(width: 64, alignment: .trailing)
        }
    }
}
