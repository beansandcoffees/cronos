import SwiftUI
import AppKit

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
/// Product Identity v1: one vertical scroll area holds the header row
/// (ochre wordmark left, "SETTINGS" title right), the grouped sections,
/// and the footer — the footer sits directly on the window background with
/// no card or divider. The grouped sections are custom views instead of a
/// grouped `Form`: the Form drew an opaque rounded container around every
/// section (including the footer), and native segmented controls ignore
/// inherited fonts. The palette is adaptive (Pale Mineral/Soft Mineral/
/// Mineral Grey in light, Carbon Grey/#34393C in dark); all Settings text
/// uses the bundled IBM Plex Mono, including control values, segmented
/// labels, buttons, and picker menus. Controls, bindings, validation and
/// persistence are untouched.
struct SettingsView: View {

    @ObservedObject var settings: AppearanceSettings

    /// Reports the natural (unclipped) height of the whole scrollable
    /// content whenever the layout changes — for example when the
    /// conditional Cards section appears in Flip mode. The window
    /// controller derives the window height limit from it.
    var onNaturalHeightChange: ((CGFloat) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    /// Tracks which footer link is hovered so its text underlines.
    private enum FooterLink {
        case github
        case muMechanics
    }

    @State private var hoveredFooterLink: FooterLink?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                brandingHeader

                clockStyleSection

                if settings.clockStyle == .flip {
                    cardsSection
                }

                timeSection

                dateSection

                footer
            }
            .padding(.horizontal, 20)
            // Baseline typeface for all Settings-owned text; controls that
            // render their own text (buttons, picker labels) inherit it,
            // and the helpers below set explicit faces where needed.
            .font(Branding.SettingsFont.regular.font(13))
            // Keep the content at its natural height: without this, the
            // VStack stretches to the viewport on newer macOS versions,
            // which would both pollute the measured natural height and
            // leave an empty area below the footer in tall windows.
            .fixedSize(horizontal: false, vertical: true)
            .background(heightReporter)
        }
        .background(Branding.windowBackground(colorScheme))
        .frame(minWidth: 460)
        .onAppear {
            // Formatters cache their style; rebuild on open in case the
            // system locale changed while the app was running.
            settings.invalidateFormatters()
        }
    }

    /// Measures the natural content height through an invisible
    /// `GeometryReader` behind the content `VStack` and forwards it to the
    /// window controller.
    private var heightReporter: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear { onNaturalHeightChange?(geo.size.height) }
                .onChange(of: geo.size.height) { _, newHeight in
                    onNaturalHeightChange?(newHeight)
                }
        }
    }

    // MARK: - Sections

    private var clockStyleSection: some View {
        groupedSection("Clock Style") {
            settingsRow("Style") {
                segmentedControl(
                    selection: $settings.clockStyle,
                    options: ClockStyle.allCases.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Clock Style"
                )
            }
        }
    }

    private var cardsSection: some View {
        groupedSection("Cards") {
            settingsRow("Appearance") {
                segmentedControl(
                    selection: $settings.flipCardTheme,
                    options: FlipCardTheme.allCases.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Card Appearance"
                )
            }

            rowSeparator

            if settings.flipCardTheme == .custom {
                settingsRow("Color") {
                    ColorPicker("", selection: $settings.flipCustomCardColor, supportsOpacity: false)
                        .labelsHidden()
                        .accessibilityLabel("Card Color")
                }

                rowSeparator
            }

            settingsRow("Border Color") {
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
            }

            rowSeparator

            settingsRow("Spacing") {
                sizeSlider(
                    value: $settings.flipCardSpacing,
                    in: AppearanceSettings.flipCardSpacingRange,
                    format: "%.0f pt",
                    accessibilityLabel: "Card Spacing"
                )
            }
        }
    }

    private var timeSection: some View {
        groupedSection("Time") {
            settingsRow("Family") {
                settingsMenu(
                    selection: $settings.timeFontFamily,
                    options: ClockFontFamily.availableFamilies.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Time Font Family"
                )
            }

            rowSeparator

            settingsRow("Weight") {
                settingsMenu(
                    selection: $settings.timeFontWeight,
                    options: settings.timeFontFamily.supportedWeights.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Time Font Weight"
                )
            }

            rowSeparator

            settingsRow("Size") {
                sizeSlider(
                    value: $settings.timeFontSize,
                    in: AppearanceSettings.timeFontSizeRange,
                    accessibilityLabel: "Time Font Size"
                )
            }

            if settings.clockStyle == .digital {
                rowSeparator

                settingsRow("Letter Spacing") {
                    sizeSlider(
                        value: $settings.letterSpacing,
                        in: AppearanceSettings.letterSpacingRange,
                        step: 0.5,
                        format: "%+.1f pt",
                        accessibilityLabel: "Time Letter Spacing"
                    )
                }
            }

            rowSeparator

            settingsRow("Color") {
                ColorPicker("", selection: $settings.timeColor, supportsOpacity: false)
                    .labelsHidden()
                    .accessibilityLabel("Time Color")
            }

            rowSeparator

            settingsRow("Format") {
                segmentedControl(
                    selection: $settings.is24Hour,
                    options: [(label: "24-hour", value: true), (label: "12-hour AM/PM", value: false)],
                    accessibilityLabel: "Time Format"
                )
            }

            rowSeparator

            settingsRow("Show Seconds") {
                Toggle("", isOn: $settings.showSeconds)
                    .labelsHidden()
                    // `.tint` alone is ignored by the macOS switch style;
                    // SwitchToggleStyle(tint:) colors the "on" track.
                    .toggleStyle(SwitchToggleStyle(tint: Branding.accent(colorScheme)))
                    .accessibilityLabel("Show Seconds")
            }

            rowSeparator

            settingsRow("Copy Font to Date") {
                Button("Copy Font to Date") {
                    settings.applyTimeFontToDate()
                }
                .help("One-time action: copy the time font family and weight to the date.")
                .accessibilityLabel("Copy Time Font to Date")
            }
        }
    }

    private var dateSection: some View {
        groupedSection("Date") {
            settingsRow("Show Date") {
                Toggle("", isOn: $settings.showDate)
                    .labelsHidden()
                    .toggleStyle(SwitchToggleStyle(tint: Branding.accent(colorScheme)))
                    .accessibilityLabel("Show Date")
            }

            rowSeparator

            settingsRow("Family") {
                settingsMenu(
                    selection: $settings.dateFontFamily,
                    options: ClockFontFamily.availableFamilies.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Date Font Family"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Weight") {
                settingsMenu(
                    selection: $settings.dateFontWeight,
                    options: settings.dateFontFamily.supportedWeights.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Date Font Weight"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Size") {
                sizeSlider(
                    value: $settings.dateFontSize,
                    in: AppearanceSettings.dateFontSizeRange,
                    accessibilityLabel: "Date Font Size"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Letter Spacing") {
                sizeSlider(
                    value: $settings.dateLetterSpacing,
                    in: AppearanceSettings.dateLetterSpacingRange,
                    step: 0.5,
                    format: "%+.1f pt",
                    accessibilityLabel: "Date Letter Spacing"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Date Color") {
                ColorPicker("", selection: $settings.dateColor, supportsOpacity: false)
                    .labelsHidden()
                    .accessibilityLabel("Date Color")
                    .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Date Format") {
                settingsMenu(
                    selection: $settings.dateFormat,
                    options: DateFormatStyle.allCases.map { (label: $0.label, value: $0) },
                    accessibilityLabel: "Date Format"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Distance from Time") {
                sizeSlider(
                    value: $settings.spacing,
                    in: AppearanceSettings.spacingRange,
                    format: "%.0f pt",
                    accessibilityLabel: "Distance from Time"
                )
                .disabled(!settings.showDate)
            }

            rowSeparator

            settingsRow("Copy Font to Time") {
                Button("Copy Font to Time") {
                    settings.applyDateFontToTime()
                }
                .disabled(!settings.showDate)
                .help("One-time action: copy the date font family and weight to the time.")
                .accessibilityLabel("Copy Date Font to Time")
            }
        }
    }

    // MARK: - Custom grouped layout

    /// One branded group: heading above a rounded Soft Mineral card. This
    /// replaces the grouped `Form`, whose section container drew an opaque
    /// rounded surface that could not be cleared for the footer.
    private func groupedSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(Branding.SettingsFont.medium.font(15))
                .tracking(0.6)
                .foregroundStyle(Branding.text(colorScheme))
                .padding(.leading, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Branding.rowBackground(colorScheme))
            )
        }
        .padding(.bottom, 22)
    }

    /// One settings row: label left, control right, inside the group card.
    private func settingsRow<Control: View>(
        _ title: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack {
            brandLabel(title)
                // Never wrap a row label: the row layout has room for the
                // longest label ("Distance from Time") at the narrowest
                // supported window, and wrapping would break the shared
                // slider grid below.
                .fixedSize()
            Spacer()
            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    /// Subtle separator between two rows inside a group card.
    private var rowSeparator: some View {
        Divider()
            .overlay(Branding.separator(colorScheme))
            .padding(.leading, 16)
    }

    // MARK: - Footer

    /// Footer at the end of the scrollable Settings content, painted
    /// directly on the window background — no card, border, divider, or
    /// alternate fill. Row 1: the GitHub star link (`star.fill` + label as
    /// one link). Row 2: the bundle version in Ochre Yellow on the left,
    /// the "Made by" mū:mechanics link (red logo, full label, fixed
    /// proportions) on the right — same visual line, GitHub link and
    /// version share the same leading edge. Hover shows a pointing-hand
    /// cursor and underlines the link text; keyboard focus and activation
    /// stay with the native `Link` elements. The version label is hidden
    /// when the bundle metadata is absent (e.g. a plain `swift run` build).
    private var footer: some View {
        VStack(alignment: .leading, spacing: 16) {
            githubLink

            HStack(alignment: .center, spacing: 12) {
                if let version = versionLabel {
                    Text(version)
                        .font(Branding.SettingsFont.regular.font(13))
                        .foregroundStyle(Branding.ochre)
                }
                Spacer()
                madeByLink
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Deliberate gap after the last settings group and a modest bottom
        // inset after the footer.
        .padding(.top, 40)
        .padding(.bottom, 26)
    }

    /// "star.fill" + label as one link to the public repository.
    private var githubLink: some View {
        Link(destination: Branding.githubURL) {
            HStack(spacing: 7) {
                Image(systemName: "star.fill")
                Text("Star crønøs on GitHub")
                    .font(Branding.SettingsFont.regular.font(13))
                    .underline(hoveredFooterLink == .github)
            }
            .foregroundStyle(Branding.text(colorScheme))
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Star crønøs on GitHub")
        .help("Opens github.com/beansandcoffees/cronos")
        .onHover { hovering in
            setFooterHover(hovering, link: .github)
        }
    }

    /// "Made by" + red mū: logo as one link to the crønøs product page.
    /// `fixedSize` keeps the full label visible without truncation;
    /// the logo keeps its intrinsic aspect ratio.
    private var madeByLink: some View {
        Link(destination: Branding.muMechanicsURL) {
            HStack(spacing: 6) {
                Text("Made by")
                    .font(Branding.SettingsFont.regular.font(13))
                    .underline(hoveredFooterLink == .muMechanics)
                if let mark = Branding.muMechanicsMark {
                    Image(nsImage: mark)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 14)
                }
            }
            .foregroundStyle(Branding.text(colorScheme))
            .fixedSize()
            .contentShape(Rectangle())
        }
        .accessibilityLabel("crønøs product page on mū:mechanics")
        .help("Opens the crønøs product page on mū:mechanics")
        .onHover { hovering in
            setFooterHover(hovering, link: .muMechanics)
        }
    }

    /// Hover feedback for a footer link: pointing-hand cursor over the
    /// full clickable area plus the text underline handled by
    /// `hoveredFooterLink`.
    private func setFooterHover(_ hovering: Bool, link: FooterLink) {
        if hovering {
            NSCursor.pointingHand.push()
        } else {
            NSCursor.pop()
        }
        hoveredFooterLink = hovering ? link : (hoveredFooterLink == link ? nil : hoveredFooterLink)
    }

    /// "v<version>" from `CFBundleShortVersionString`, or nil when absent.
    private var versionLabel: String? {
        guard let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
              !version.isEmpty else { return nil }
        return "v" + version
    }

    // MARK: - Header

    /// One header row aligned to the content margins: the ochre wordmark
    /// on the left (leading edge matches the section headings) and the
    /// "SETTINGS" title in IBM Plex Mono SemiBold on the right, vertically
    /// centered with the wordmark. The top padding clears the traffic-light
    /// area of the transparent title bar.
    private var brandingHeader: some View {
        HStack(alignment: .center) {
            if let wordmark = Branding.wordmark {
                Image(nsImage: wordmark)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 116)
            }
            Spacer()
            Text("SETTINGS")
                .font(Branding.SettingsFont.semibold.font(22))
                .tracking(2)
                .foregroundStyle(Branding.text(colorScheme))
        }
        .padding(.top, 26)
        .padding(.bottom, 18)
    }

    // MARK: - Text helpers

    /// Row label: IBM Plex Mono Regular, 6% tracking, adaptive Settings
    /// text color (Carbon Grey in light, Pale Mineral in dark).
    private func brandLabel(_ title: String) -> some View {
        Text(title)
            .font(Branding.SettingsFont.regular.font(13))
            .tracking(0.78) // 13 pt × 6%
            .foregroundStyle(Branding.text(colorScheme))
    }

    // MARK: - Controls

    /// Menu picker rendered in IBM Plex Mono with an adaptive chevron:
    /// native menus draw the hovered/keyboard-highlighted row with the
    /// system blue accent outside our styling control, so this opens a
    /// small Settings-only popover instead. The trigger shows the selected
    /// option; the popover lists the options with a Carbon Grey highlight
    /// (Pale Mineral text in both appearances) and a checkmark on the
    /// committed selection. Navigating the highlight never changes the
    /// stored value — only a confirmed choice does.
    private func settingsMenu<Value: Hashable>(
        selection: Binding<Value>,
        options: [(label: String, value: Value)],
        accessibilityLabel: String
    ) -> some View {
        SettingsMenuPicker(
            selection: selection,
            options: options,
            accessibilityLabel: accessibilityLabel
        )
    }

    /// A segmented control rendered with the bundled IBM Plex Mono. Native
    /// `Picker.pickerStyle(.segmented)` maps to `NSSegmentedControl`, which
    /// ignores inherited and explicit fonts. Keyboard focus lands on the
    /// whole control (Tab/Shift-Tab); Left/Right then move focus and
    /// selection to the adjacent option (`onMoveCommand`), showing a
    /// visible focus ring on the focused segment. Selection, disabled
    /// states, mouse interaction, and VoiceOver selection state are
    /// preserved.
    private func segmentedControl<Value: Hashable>(
        selection: Binding<Value>,
        options: [(label: String, value: Value)],
        accessibilityLabel: String
    ) -> some View {
        SegmentedSettingsControl(
            selection: selection,
            options: options,
            accessibilityLabel: accessibilityLabel
        )
    }

    /// A compact, tick-free slider with a fixed track width and a
    /// right-aligned value label in the existing fixed-width column.
    /// `format` controls the label's number formatting (letter spacing
    /// shows a sign and one decimal, sizes are shown without decimals).
    ///
    /// The fixed track width keeps all six sliders on one shared track
    /// column whose start sits around the window's middle; at wider
    /// window sizes only the flexible gap between label and track grows,
    /// never the track itself. The width is chosen for the narrowest
    /// supported window (460 pt): the longest slider label
    /// ("Distance from Time", 155 pt in the bundled IBM Plex Mono) plus
    /// track, value column, and paddings fit there without clipping or
    /// wrapping.
    private func sizeSlider(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1,
        format: String = "%.0f pt",
        accessibilityLabel: String
    ) -> some View {
        HStack {
            SteppedSettingsSlider(
                value: value,
                in: range,
                step: step,
                format: format,
                accessibilityLabel: accessibilityLabel,
                fillColor: Branding.nsAccent(colorScheme)
            )
            .frame(width: 140)
            Text(String(format: format, value.wrappedValue))
                .font(Branding.SettingsFont.regular.font(13))
                .frame(width: 64, alignment: .trailing)
        }
    }
}

/// Native, tick-free slider with exact keyboard steps.
///
/// Replaces the SwiftUI `Slider`: since macOS 26, a stepped SwiftUI
/// slider draws tick marks automatically and offers no API to hide them,
/// while a tick-less quantized binding loses keyboard precision — the
/// native control moves about 5 % of its range per arrow keypress
/// (verified: 5.5 pt on the 10–120 size range, 0.7 pt on the −2…12
/// letter-spacing range), which rounding would either swallow or
/// inflate.
///
/// A plain `NSSlider` with `numberOfTickMarks = 0` and
/// `altIncrementValue = step` was verified to move exactly one
/// configured step per Left/Right/Up/Down press (including the 0.5 pt
/// letter-spacing steps), with and without the Option key. Drag and
/// click quantization happens in the action handler: the raw value is
/// rounded onto the value grid (and the knob snapped there) before it is
/// written through to the binding, so interactions commit exactly the
/// values the stepped slider used to produce.
private struct SteppedSettingsSlider: NSViewRepresentable {

    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    let accessibilityLabel: String
    /// Brand fill of the filled track portion (Carbon Grey light / Pale
    /// Mineral dark — the same tokens as the Settings toggles), replacing
    /// the system-blue accent fill. Thumb and unfilled track stay native.
    let fillColor: NSColor

    init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double,
        format: String,
        accessibilityLabel: String,
        fillColor: NSColor
    ) {
        self._value = value
        self.range = range
        self.step = step
        self.format = format
        self.accessibilityLabel = accessibilityLabel
        self.fillColor = fillColor
    }

    func makeNSView(context: Context) -> SteppedSliderControl {
        let slider = SteppedSliderControl(
            value: value,
            minValue: range.lowerBound,
            maxValue: range.upperBound,
            step: step
        )
        slider.range = range
        slider.format = format
        slider.onValueChange = { value = $0 }
        slider.setAccessibilityLabel(accessibilityLabel)
        slider.trackFillColor = fillColor
        return slider
    }

    func updateNSView(_ slider: SteppedSliderControl, context: Context) {
        slider.isEnabled = context.environment.isEnabled
        // Re-applied on every SwiftUI update, so an appearance change while
        // the Settings window is open swaps the fill color immediately.
        slider.trackFillColor = fillColor
        // Sync external changes (defaults, restored settings) without
        // re-quantizing: a stored legacy value like 27.5 passes through
        // the model unmodified and only snaps onto the grid on the next
        // interaction.
        if abs(slider.doubleValue - value) > 0.0001 {
            slider.doubleValue = value
        }
    }
}

/// The slider control itself: a plain AppKit slider with no tick marks,
/// exact per-press keyboard steps, quantized interaction values, and a
/// spoken accessibility value matching the visible formatted label.
/// VoiceOver's adjust actions (`accessibilityPerformIncrement` /
/// `Decrement`) honor `altIncrementValue`, so assistive tech steps
/// exactly one configured value per action (verified empirically).
final class SteppedSliderControl: NSSlider {

    var step: Double = 1
    var range: ClosedRange<Double> = 0...1
    var format = "%.0f pt"
    var onValueChange: ((Double) -> Void)?

    init(value: Double, minValue: Double, maxValue: Double, step: Double) {
        super.init(frame: .zero)
        self.doubleValue = value
        self.minValue = minValue
        self.maxValue = maxValue
        self.step = step
        altIncrementValue = step
        isContinuous = true
        numberOfTickMarks = 0
        target = self
        action = #selector(sliderChanged)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// User interaction (drag, track click, arrow keys): snap the raw
    /// value onto the value grid, move the knob there, and write through
    /// to the binding. Programmatic `doubleValue` assignments never fire
    /// the action, so external syncs cannot loop.
    @objc private func sliderChanged() {
        commit(Self.quantized(doubleValue, step: step, in: range))
    }

    private func commit(_ newValue: Double) {
        doubleValue = newValue
        onValueChange?(newValue)
    }

    /// Rounds `raw` onto the value grid and clamps into the range.
    private static func quantized(_ raw: Double, step: Double, in range: ClosedRange<Double>) -> Double {
        min(max((raw / step).rounded() * step, range.lowerBound), range.upperBound)
    }

    /// The spoken value matches the visible formatted label.
    override func accessibilityValue() -> Any? {
        String(format: format, doubleValue)
    }
}

/// Segmented control with IBM Plex Mono labels, adaptive selection styling,
/// and Left/Right keyboard navigation between segments.
private struct SegmentedSettingsControl<Value: Hashable>: View {

    let selection: Binding<Value>
    let options: [(label: String, value: Value)]
    let accessibilityLabel: String

    @Environment(\.colorScheme) private var colorScheme
    /// Keyboard focus on the whole control: set by Tab and programmatically
    /// by clicks. With container focus, `onMoveCommand` receives Left/Right
    /// for adjacent selection — the moving selection pill doubles as the
    /// visible focus indicator.
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 1) {
            ForEach(options.indices, id: \.self) { index in
                segment(index)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Branding.separator(colorScheme).opacity(0.55))
        )
        .overlay {
            if isFocused {
                // The single, adaptive keyboard-focus indicator: shown only
                // while the control holds keyboard focus (Tab in), hidden
                // when focus leaves (Tab out, outside click). Mouse clicks
                // release focus, so selection shows as the pill alone.
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Branding.text(colorScheme), lineWidth: 1.5)
            }
        }
        .focusable(true)
        .focused($isFocused)
        .modifier(SuppressSystemFocusRing())
        .onMoveCommand { direction in
            moveSelection(direction)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(options.first { $0.value == selection.wrappedValue }?.label ?? "")
    }

    private var selectedIndex: Int? {
        options.firstIndex { $0.value == selection.wrappedValue }
    }

    /// Left/Right move the selection to the adjacent option while the
    /// control holds keyboard focus; the moving selection pill doubles as
    /// the visible focus indicator. Up/Down are ignored.
    private func moveSelection(_ direction: MoveCommandDirection) {
        guard options.count > 1 else { return }
        let current = selectedIndex ?? 0
        let next: Int
        switch direction {
        case .left: next = max(current - 1, 0)
        case .right: next = min(current + 1, options.count - 1)
        default: return
        }
        selection.wrappedValue = options[next].value
    }

    private func segment(_ index: Int) -> some View {
        let option = options[index]
        let isSelected = option.value == selection.wrappedValue
        return Button {
            // Mouse interaction: select without keeping keyboard focus, so
            // no focus outline is shown (arrows are available after Tab).
            isFocused = false
            selection.wrappedValue = option.value
        } label: {
            Text(option.label)
                .font(Branding.SettingsFont.regular.font(12))
                .padding(.horizontal, 11)
                .padding(.vertical, 3)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.18) : Color.white)
                            .shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
                    }
                }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Branding.text(colorScheme))
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Removes the system-drawn (blue) focus effect so the control shows only
/// its own adaptive focus indicator. `focusEffectDisabled` requires
/// macOS 15; on macOS 14 the system ring would remain (documented).
private struct SuppressSystemFocusRing: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.focusEffectDisabled()
        } else {
            content
        }
    }
}

/// Settings-only menu picker: the existing pill trigger opens a small
/// popover with the options in IBM Plex Mono. The hovered or
/// keyboard-highlighted row uses Carbon Grey with Pale Mineral text in
/// both appearances; the checkmark marks the committed selection. Moving
/// the highlight never changes the stored value — only mouse click or
/// Return confirms. Escape (and outside click) dismisses without change.
private struct SettingsMenuPicker<Value: Hashable>: View {

    let selection: Binding<Value>
    let options: [(label: String, value: Value)]
    let accessibilityLabel: String

    @Environment(\.colorScheme) private var colorScheme
    @State private var isOpen = false
    @State private var highlightedIndex: Int?

    private var selectedIndex: Int? {
        options.firstIndex { $0.value == selection.wrappedValue }
    }

    var body: some View {
        Button {
            highlightedIndex = selectedIndex
            isOpen = true
        } label: {
            HStack(spacing: 6) {
                Text(options.first { $0.value == selection.wrappedValue }?.label ?? "")
                    .font(Branding.SettingsFont.regular.font(13))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Branding.accent(colorScheme))
            }
            .foregroundStyle(Branding.text(colorScheme))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color.white)
            )
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            SettingsMenuPopoverContent(
                selection: selection,
                options: options,
                highlightedIndex: $highlightedIndex,
                dismiss: { isOpen = false }
            )
        }
        .accessibilityLabel(accessibilityLabel)
    }
}

/// The popover content for `SettingsMenuPicker`.
private struct SettingsMenuPopoverContent<Value: Hashable>: View {

    let selection: Binding<Value>
    let options: [(label: String, value: Value)]
    @Binding var highlightedIndex: Int?
    let dismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var listFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                row(index)
            }
        }
        .padding(6)
        .frame(minWidth: 150)
        .focusable(true)
        .focused($listFocused)
        .modifier(SuppressSystemFocusRing())
        .onAppear {
            listFocused = true
            if highlightedIndex == nil {
                highlightedIndex = options.firstIndex { $0.value == selection.wrappedValue }
            }
        }
        .onMoveCommand { direction in
            // Arrow keys move the highlight only — the stored value stays
            // untouched until a choice is confirmed (Return or click).
            guard let current = highlightedIndex else { return }
            let next: Int
            switch direction {
            case .up: next = max(current - 1, 0)
            case .down: next = min(current + 1, options.count - 1)
            default: return
            }
            highlightedIndex = next
        }
        .onKeyPress(keys: [KeyEquivalent("\r")]) { _ in
            if let index = highlightedIndex {
                selection.wrappedValue = options[index].value
                dismiss()
            }
            return .handled
        }
        .onExitCommand {
            // Escape dismisses without changing the stored value.
            dismiss()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Options")
    }

    private func row(_ index: Int) -> some View {
        let option = options[index]
        let isHighlighted = highlightedIndex == index
        return Button {
            selection.wrappedValue = option.value
            dismiss()
        } label: {
            HStack {
                Text(option.label)
                    .font(Branding.SettingsFont.regular.font(13))
                Spacer()
                if option.value == selection.wrappedValue {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background {
                if isHighlighted {
                    // Carbon Grey row with Pale Mineral text in both
                    // appearances — never the system blue highlight.
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Branding.accent(.light))
                }
            }
            .foregroundStyle(isHighlighted ? Branding.text(.dark) : Branding.text(colorScheme))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering { highlightedIndex = index }
        }
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(option.value == selection.wrappedValue ? [.isSelected] : [])
    }
}
