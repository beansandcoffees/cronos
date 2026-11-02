import SwiftUI

/// The Settings window content, organized into four sections:
///
/// - **Clock Style** — the clock face.
/// - **Cards** (Flip only) — card appearance, custom card color, border
///   color, and card spacing.
/// - **Time** — time typography (family, weight, size), digital-only letter
///   spacing, time color, time format, the optional seconds display, and
///   the one-time "Copy Font to Date" action.
/// - **Date** — date visibility and typography, date letter spacing, date
///   color, date format, distance from the time, and the one-time
///   "Copy Font to Time" action.
///
/// Every control writes through to `AppearanceSettings`, so the clock
/// reacts immediately and persistence happens automatically.
///
/// Visual branding v0.1: a centered `cronos-wordmark.pdf` header with a
/// "SETTINGS" subtitle sits above the form; section headings and row labels
/// use the brand color; grouped rows get a very light gold tint on white.
/// Controls, bindings, validation and persistence are untouched.
struct SettingsView: View {

    @ObservedObject var settings: AppearanceSettings

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            brandingHeader

            Form {
                Section {
                    LabeledContent {
                        Picker("", selection: $settings.clockStyle) {
                            ForEach(ClockStyle.allCases) { style in
                                Text(style.label).tag(style)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .fixedSize()
                        .accessibilityLabel("Clock Style")
                    } label: {
                        brandLabel("Style")
                    }
                    .brandRow()
                } header: {
                    sectionHeader("Clock Style")
                }

                if settings.clockStyle == .flip {
                    Section {
                        LabeledContent {
                            Picker("", selection: $settings.flipCardTheme) {
                                ForEach(FlipCardTheme.allCases) { theme in
                                    Text(theme.label).tag(theme)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .fixedSize()
                            .accessibilityLabel("Card Appearance")
                        } label: {
                            brandLabel("Appearance")
                        }
                        .brandRow()

                        if settings.flipCardTheme == .custom {
                            LabeledContent {
                                ColorPicker("", selection: $settings.flipCustomCardColor, supportsOpacity: false)
                                    .labelsHidden()
                                    .accessibilityLabel("Card Color")
                            } label: {
                                brandLabel("Color")
                            }
                            .brandRow()
                        }

                        LabeledContent {
                            ColorPicker(
                                "",
                                selection: Binding(
                                    get: { settings.effectiveCardBorderColor(colorScheme: colorScheme) },
                                    set: { settings.flipCardBorderColor = $0 }
                                ),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                            .accessibilityLabel("Card Border Color")
                        } label: {
                            brandLabel("Border Color")
                        }
                        .brandRow()

                        LabeledContent {
                            sizeSlider(
                                value: $settings.flipCardSpacing,
                                in: AppearanceSettings.flipCardSpacingRange,
                                format: "%.0f pt",
                                accessibilityLabel: "Card Spacing"
                            )
                        } label: {
                            brandLabel("Spacing")
                        }
                        .brandRow()
                    } header: {
                        sectionHeader("Cards")
                    }
                }

                Section {
                    LabeledContent {
                        familyPicker(
                            selection: $settings.timeFontFamily,
                            accessibilityLabel: "Time Font Family"
                        )
                    } label: {
                        brandLabel("Family")
                    }
                    .brandRow()

                    LabeledContent {
                        weightPicker(
                            selection: $settings.timeFontWeight,
                            family: settings.timeFontFamily,
                            accessibilityLabel: "Time Font Weight"
                        )
                    } label: {
                        brandLabel("Weight")
                    }
                    .brandRow()

                    LabeledContent {
                        sizeSlider(
                            value: $settings.timeFontSize,
                            in: AppearanceSettings.timeFontSizeRange,
                            accessibilityLabel: "Time Font Size"
                        )
                    } label: {
                        brandLabel("Size")
                    }
                    .brandRow()

                    if settings.clockStyle == .digital {
                        LabeledContent {
                            sizeSlider(
                                value: $settings.letterSpacing,
                                in: AppearanceSettings.letterSpacingRange,
                                step: 0.5,
                                format: "%+.1f pt",
                                accessibilityLabel: "Time Letter Spacing"
                            )
                        } label: {
                            brandLabel("Letter Spacing")
                        }
                        .brandRow()
                    }

                    LabeledContent {
                        ColorPicker("", selection: $settings.timeColor, supportsOpacity: false)
                            .labelsHidden()
                            .accessibilityLabel("Time Color")
                    } label: {
                        brandLabel("Color")
                    }
                    .brandRow()

                    LabeledContent {
                        Picker("", selection: $settings.is24Hour) {
                            Text("24-hour").tag(true)
                            Text("12-hour AM/PM").tag(false)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .fixedSize()
                        .accessibilityLabel("Time Format")
                    } label: {
                        brandLabel("Format")
                    }
                    .brandRow()

                    LabeledContent {
                        Toggle("", isOn: $settings.showSeconds)
                            .labelsHidden()
                            .accessibilityLabel("Show Seconds")
                    } label: {
                        brandLabel("Show Seconds")
                    }
                    .brandRow()

                    LabeledContent {
                        Button("Copy Font to Date") {
                            settings.applyTimeFontToDate()
                        }
                        .help("One-time action: copy the time font family and weight to the date.")
                        .accessibilityLabel("Copy Time Font to Date")
                    } label: {
                        brandLabel("Copy Font to Date")
                    }
                    .brandRow()
                } header: {
                    sectionHeader("Time")
                }

                Section {
                    Toggle(isOn: $settings.showDate) {
                        brandLabel("Show Date")
                    }
                    .accessibilityLabel("Show Date")
                    .brandRow()

                    LabeledContent {
                        familyPicker(
                            selection: $settings.dateFontFamily,
                            accessibilityLabel: "Date Font Family"
                        )
                            .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Family")
                    }
                    .brandRow()

                    LabeledContent {
                        weightPicker(
                            selection: $settings.dateFontWeight,
                            family: settings.dateFontFamily,
                            accessibilityLabel: "Date Font Weight"
                        )
                            .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Weight")
                    }
                    .brandRow()

                    LabeledContent {
                        sizeSlider(
                            value: $settings.dateFontSize,
                            in: AppearanceSettings.dateFontSizeRange,
                            accessibilityLabel: "Date Font Size"
                        )
                        .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Size")
                    }
                    .brandRow()

                    LabeledContent {
                        sizeSlider(
                            value: $settings.dateLetterSpacing,
                            in: AppearanceSettings.dateLetterSpacingRange,
                            step: 0.5,
                            format: "%+.1f pt",
                            accessibilityLabel: "Date Letter Spacing"
                        )
                        .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Letter Spacing")
                    }
                    .brandRow()

                    LabeledContent {
                        ColorPicker("", selection: $settings.dateColor, supportsOpacity: false)
                            .labelsHidden()
                            .accessibilityLabel("Date Color")
                            .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Date Color")
                    }
                    .brandRow()

                    LabeledContent {
                        Picker("", selection: $settings.dateFormat) {
                            ForEach(DateFormatStyle.allCases) { style in
                                Text(style.label).tag(style)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize()
                        .accessibilityLabel("Date Format")
                        .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Date Format")
                    }
                    .brandRow()

                    LabeledContent {
                        sizeSlider(
                            value: $settings.spacing,
                            in: AppearanceSettings.spacingRange,
                            format: "%.0f pt",
                            accessibilityLabel: "Distance from Time"
                        )
                        .disabled(!settings.showDate)
                    } label: {
                        brandLabel("Distance from Time")
                    }
                    .brandRow()

                    LabeledContent {
                        Button("Copy Font to Time") {
                            settings.applyDateFontToTime()
                        }
                        .disabled(!settings.showDate)
                        .help("One-time action: copy the date font family and weight to the time.")
                        .accessibilityLabel("Copy Date Font to Time")
                    } label: {
                        brandLabel("Copy Font to Time")
                    }
                    .brandRow()
                } header: {
                    sectionHeader("Date")
                }
            }
            .formStyle(.grouped)
            // Replace the default gray material with the pure white window
            // background so the brand-tinted row backgrounds read as
            // "white with a 5% gold wash".
            .scrollContentBackground(.hidden)
        }
        .background(Color.white)
        .frame(minWidth: 460)
        .onAppear {
            // Formatters cache their style; rebuild on open in case the
            // system locale changed while the app was running.
            settings.invalidateFormatters()
        }
    }

    // MARK: - Branding helpers

    /// Centered wordmark + "SETTINGS" subtitle. The wordmark keeps its
    /// intrinsic aspect ratio (112.44 × 18 pt) at 116 pt display width.
    private var brandingHeader: some View {
        VStack(spacing: 0) {
            if let wordmark = Branding.wordmark {
                Image(nsImage: wordmark)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 116)
                    .padding(.top, 36)
            }
            Text("SETTINGS")
                .font(.system(size: 9, weight: .medium))
                .tracking(4.5) // 9 pt × 50%
                .foregroundStyle(Branding.gold)
                .padding(.top, 12)
                .padding(.bottom, 28) // ≈36 pt together with the Form's own top inset
        }
        .frame(maxWidth: .infinity)
    }

    /// Section heading: SF Pro Display Bold, uppercase, 25% tracking,
    /// brand color.
    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(2.75) // 11 pt × 25%
            .foregroundStyle(Branding.gold)
            .textCase(nil)
    }

    /// Row label: SF Pro Display Regular, 6% tracking, darkened brand
    /// variant (small text needs the contrast headroom).
    private func brandLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .regular))
            .tracking(0.78) // 13 pt × 6%
            .foregroundStyle(Branding.label)
    }

    /// Family picker listing only the faces actually installed on this Mac.
    /// `accessibilityLabel` names the owning concept (e.g. "Time Font
    /// Family") since the visible row label is just "Family" and both the
    /// Time and Date sections reuse it.
    private func familyPicker(
        selection: Binding<ClockFontFamily>,
        accessibilityLabel: String
    ) -> some View {
        Picker("", selection: selection) {
            ForEach(ClockFontFamily.availableFamilies) { family in
                Text(family.label).tag(family)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
        .accessibilityLabel(accessibilityLabel)
    }

    /// Weight picker listing only the weights the family actually provides.
    private func weightPicker(
        selection: Binding<ClockFontWeight>,
        family: ClockFontFamily,
        accessibilityLabel: String
    ) -> some View {
        Picker("", selection: selection) {
            ForEach(family.supportedWeights) { weight in
                Text(weight.label).tag(weight)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
        .accessibilityLabel(accessibilityLabel)
    }

    /// A slider with a right-aligned value label. `format` controls the
    /// label's number formatting (letter spacing shows a sign and one
    /// decimal, sizes are shown without decimals).
    private func sizeSlider(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1,
        format: String = "%.0f pt",
        accessibilityLabel: String
    ) -> some View {
        HStack {
            Slider(value: value, in: range, step: step)
                .accessibilityLabel(accessibilityLabel)
            Text(String(format: format, value.wrappedValue))
                .monospacedDigit()
                .frame(width: 64, alignment: .trailing)
        }
    }
}

extension View {
    /// Row background: very light gold tint over the white window
    /// background, applied to every settings row.
    fileprivate func brandRow() -> some View {
        listRowBackground(Branding.rowBackground)
    }
}
