import SwiftUI

/// Layout metrics of the flip clock, all derived from the appearance time
/// font size so the Time Font Size slider controls the flip face as well.
enum FlipClockLayout {
    /// Width of one digit card.
    static func cardWidth(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 1.15 }

    /// Height of one digit card; taller than wide, like a classic
    /// split-flap card.
    static func cardHeight(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 1.55 }

    /// Digit size inside a card.
    static func digitFontSize(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 0.95 }

    /// Size of the AM/PM indicator beside the cards.
    static func indicatorFontSize(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 0.22 }

    /// Top inset of the AM/PM indicator, aligning it near the top edge of
    /// the adjacent card.
    static func indicatorTopInset(for cardHeight: CGFloat) -> CGFloat { cardHeight * 0.06 }

    /// Fixed horizontal gap between the card group and the AM/PM indicator.
    /// Deliberately independent of the adjustable card spacing so the
    /// indicator keeps a small, consistent distance.
    static func indicatorGap(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 0.10 }

    /// Horizontal room reserved for the colon between the card groups.
    static func colonWidth(for timeFontSize: CGFloat) -> CGFloat { timeFontSize * 0.30 }

    /// Diameter of one colon dot.
    static func colonDotSize(for timeFontSize: CGFloat) -> CGFloat { max(timeFontSize * 0.09, 3) }
}

/// Resolved colors for one flip card. `light` and `dark` are fixed palettes;
/// the `auto` theme resolves against the effective color scheme; `custom`
/// derives the divider and border shades automatically from the user's card
/// color. Both halves share one uniform background color — the thin
/// dividing line is the only split cue, so cards look clean and identical
/// across their width. The two separate half fields are kept deliberately:
/// a future animation can shade the halves differently while a card is
/// flipping.
///
/// The digit color is intentionally not part of the palette: digits, the
/// colon, and the AM/PM indicator all follow the independent Time Color
/// setting, so users may combine any foreground with any card background.
struct FlipCardPalette {
    let cardTop: Color
    let cardBottom: Color
    let divider: Color
    let border: Color

    static let light = FlipCardPalette(
        cardTop: Color(white: 0.96),
        cardBottom: Color(white: 0.96),
        divider: Color.black.opacity(0.18),
        border: Color.black.opacity(0.12)
    )

    static let dark = FlipCardPalette(
        cardTop: Color(white: 0.15),
        cardBottom: Color(white: 0.15),
        divider: Color.black.opacity(0.45),
        border: Color.white.opacity(0.10)
    )

    /// Custom palette: the card color applies uniformly to both halves;
    /// divider and border are the same hue darkened to stay subtle but
    /// visible on any base color. An explicitly chosen border color
    /// overrides the derived border in every theme.
    static func custom(cardColor: Color, borderColor: Color?) -> FlipCardPalette {
        FlipCardPalette(
            cardTop: cardColor,
            cardBottom: cardColor,
            divider: Self.darkened(cardColor, by: 0.8),
            border: borderColor ?? Self.darkened(cardColor, by: 0.7)
        )
    }

    static func resolve(
        theme: FlipCardTheme,
        customCardColor: Color,
        customBorderColor: Color?,
        colorScheme: ColorScheme
    ) -> FlipCardPalette {
        switch theme {
        case .light:
            return FlipCardPalette(cardTop: light.cardTop, cardBottom: light.cardBottom, divider: light.divider, border: customBorderColor ?? light.border)
        case .dark:
            return FlipCardPalette(cardTop: dark.cardTop, cardBottom: dark.cardBottom, divider: dark.divider, border: customBorderColor ?? dark.border)
        case .auto:
            let base = colorScheme == .dark ? dark : light
            return FlipCardPalette(cardTop: base.cardTop, cardBottom: base.cardBottom, divider: base.divider, border: customBorderColor ?? base.border)
        case .custom:
            return .custom(cardColor: customCardColor, borderColor: customBorderColor)
        }
    }

    /// Multiplies the color's sRGB brightness, keeping its hue.
    private static func darkened(_ color: Color, by factor: Double) -> Color {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return color }
        return Color(red: srgb.redComponent * factor,
                     green: srgb.greenComponent * factor,
                     blue: srgb.blueComponent * factor)
    }
}

/// The static split-flap clock face: four digit cards and a colon. The area
/// outside the cards is fully transparent so the clock blends into the
/// wallpaper like the digital face.
///
/// The face always shows four digits, including a leading zero for
/// single-digit hours in 12-hour mode ("03:45"), so card dimensions and the
/// layout never change with the time.
///
/// Animation note: this view is intentionally static. Each digit is a
/// separate `FlipDigitCard` with a stable identity, so a future branch can
/// add flipping transitions per changed digit without touching this layout.
struct FlipClockView: View {

    /// Two-digit hour, leading zero included.
    let hours: String

    /// Two-digit minute, leading zero included.
    let minutes: String

    /// Localized AM/PM symbol positioned beside the cards (right of the
    /// fourth card, near its top edge), or `nil` in 24-hour mode. It is an
    /// accessory outside the card group: an invisible mirror copy of the
    /// symbol on the left balances the layout, so the four cards and the
    /// colon stay exactly centered around the time anchor with and without
    /// the indicator, and switching 12/24-hour never shifts them.
    let meridiem: String?

    let theme: FlipCardTheme

    /// The user-selected custom card color; only used by the `custom`
    /// theme, and never cleared when switching between themes.
    let customCardColor: Color

    /// Optional user-selected border color; overrides the theme-derived
    /// border in every theme. `nil` keeps the derived border.
    let customBorderColor: Color?

    /// Color of the digits, the colon, and the AM/PM indicator — the
    /// independent Time Color setting.
    let digitColor: Color

    /// Appearance time font size; drives all card metrics.
    let timeFontSize: CGFloat

    /// Horizontal gap between the cards and around the colon, applied
    /// uniformly so the colon stays centered between the hour and minute
    /// groups.
    let cardSpacing: CGFloat

    /// Digit font, composed by the caller with the user-selected time font
    /// family and weight so both clock styles respond to the same setting.
    let digitFont: Font

    /// Font for the AM/PM indicator, composed by the caller.
    let indicatorFont: Font

    @Environment(\.colorScheme) private var colorScheme

    private var palette: FlipCardPalette {
        FlipCardPalette.resolve(
            theme: theme,
            customCardColor: customCardColor,
            customBorderColor: customBorderColor,
            colorScheme: colorScheme
        )
    }

    var body: some View {
        let width = FlipClockLayout.cardWidth(for: timeFontSize)
        let height = FlipClockLayout.cardHeight(for: timeFontSize)
        let indicatorGap = FlipClockLayout.indicatorGap(for: timeFontSize)
        let indicatorTopInset = FlipClockLayout.indicatorTopInset(for: height)

        HStack(alignment: .top, spacing: 0) {
            // Invisible mirror of the indicator: identical size on the
            // opposite side, so the card group remains exactly centered.
            if let meridiem {
                Text(meridiem)
                    .font(indicatorFont)
                    .hidden()
                    .padding(.leading, indicatorGap)
                    .padding(.top, indicatorTopInset)
            }

            HStack(spacing: cardSpacing) {
                FlipDigitCard(digit: String(hours.prefix(1)), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette)
                FlipDigitCard(digit: String(hours.suffix(1)), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette)
                FlipColon(
                    width: FlipClockLayout.colonWidth(for: timeFontSize),
                    dotSize: FlipClockLayout.colonDotSize(for: timeFontSize),
                    color: digitColor
                )
                FlipDigitCard(digit: String(minutes.prefix(1)), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette)
                FlipDigitCard(digit: String(minutes.suffix(1)), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette)
            }

            if let meridiem {
                Text(meridiem)
                    .font(indicatorFont)
                    .foregroundStyle(digitColor.opacity(0.85))
                    .padding(.leading, indicatorGap)
                    .padding(.top, indicatorTopInset)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(meridiem.map { "\(hours):\(minutes) \($0)" } ?? "\(hours):\(minutes)")
    }
}

/// One split-flap digit card: a rounded card with a uniform background, a
/// thin horizontal dividing line across the middle, and the digit centered
/// over both halves — the classic split-flap look without any animation.
/// The digit color comes from the independent Time Color setting.
struct FlipDigitCard: View {

    let digit: String
    let width: CGFloat
    let height: CGFloat
    let font: Font
    let digitColor: Color
    let palette: FlipCardPalette

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Rectangle().fill(palette.cardTop)
                Rectangle().fill(palette.cardBottom)
            }

            Text(digit)
                .font(font)
                .monospacedDigit()
                .foregroundStyle(digitColor)

            Rectangle()
                .fill(palette.divider)
                .frame(height: 1)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var cornerRadius: CGFloat { height * 0.09 }
}

/// The colon between the hour and minute card groups, drawn as two dots so
/// its position is independent of any font's colon glyph.
struct FlipColon: View {

    let width: CGFloat
    let dotSize: CGFloat
    let color: Color

    var body: some View {
        VStack(spacing: dotSize * 1.8) {
            Circle()
                .frame(width: dotSize, height: dotSize)
            Circle()
                .frame(width: dotSize, height: dotSize)
        }
        .foregroundStyle(color)
        .frame(width: width)
    }
}
