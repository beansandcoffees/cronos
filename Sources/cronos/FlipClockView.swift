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

/// The split-flap clock face: four digit cards and a colon (six cards and
/// a second colon when seconds are displayed). The area outside the cards
/// is fully transparent so the clock blends into the wallpaper like the
/// digital face.
///
/// The face always shows a fixed digit count, including a leading zero for
/// single-digit hours in 12-hour mode ("03:45"), so card dimensions and the
/// layout never change with the time. With seconds enabled the same rules
/// produce a fixed six-digit layout ("03:45:07").
///
/// Animation note: each digit is a separate `AnimatedFlipDigit` with a
/// stable slot. Time changes are detected by comparing the previous and the
/// current digit representation (`FlipAnimationLogic`); only changed
/// digits receive a staggered `FlipTransition` and run the continuum flip
/// in `FlipDigitFlap`. Unchanged digits keep rendering the identical static
/// card face (`FlipDigitCard`), so a transition — minute or second — never
/// disturbs the other cards, the colons, the AM/PM indicator, or the layout.
struct FlipClockView: View {

    /// Two-digit hour, leading zero included.
    let hours: String

    /// Two-digit minute, leading zero included.
    let minutes: String

    /// Two-digit second, leading zero included (`"07"`), or `nil` when the
    /// seconds display is off. `nil` renders the original four-card layout;
    /// a value adds the second card group and colon to the right. Cards,
    /// colons, and the AM/PM indicator share the same rules in both modes.
    let seconds: String?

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

    /// Proportional vertical adjustment of the digit glyph inside the card
    /// (fractions of the digit font size), composed by the caller from the
    /// time font family. Georgia's text figures need a small upward shift
    /// so the figure set centers on the card seam like lining families do;
    /// every other family uses 0. The same offset applies to the static
    /// card face and to every animated flap layer, so the resting and the
    /// split rendering stay pixel-identical.
    var digitVerticalOffset: CGFloat = 0

    @Environment(\.colorScheme) private var colorScheme

    /// Reduce Motion: flips snap straight to the new digit and keep the
    /// layout unchanged.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // The flip presentation state lives here, not in the clock model:
    // `MinuteClock` is the source of truth and neither flips stagger its
    // updates nor introduce a second timer into the time pipeline.
    @State private var presentedDigits: [String] = []

    /// Wall-clock time of the last processed update, used by
    /// `FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates:)` to snap
    /// past large jumps (sleep, manual time changes) instead of animating.
    @State private var lastUpdate: Date?

    /// Per-slot pending flip; a slot with `nil` renders its static face,
    /// which is also the resting end state between transitions. Kept empty
    /// until the first presentation commit; access goes through the safe
    /// `transition(at:)` helper, so the array size never has to be assumed
    /// anywhere (it must hold four entries without seconds and six with).
    @State private var transitions: [FlipTransition?] = []

    /// Monotonic token source for `FlipTransition.token` ("latest wins").
    @State private var tokenCounter: UInt64 = 0

    private var palette: FlipCardPalette {
        FlipCardPalette.resolve(
            theme: theme,
            customCardColor: customCardColor,
            customBorderColor: customBorderColor,
            colorScheme: colorScheme
        )
    }

    /// The current digits in render order, derived from the clock props.
    /// Purely a view of the model — never a source of truth.
    private var currentDigits: [String] {
        FlipAnimationLogic.digits(hours: hours, minutes: minutes, seconds: seconds)
    }

    /// Safe per-slot access: slots beyond the current array are treated as
    /// "no pending flip" (static face). This covers the very first render
    /// (before `onAppear` commits the presentation) and any count edge
    /// while seconds are toggled at runtime.
    private func transition(at slot: Int) -> FlipTransition? {
        slot < transitions.count ? transitions[slot] : nil
    }

    /// Applies `targets` to the presentation. Unchanged for equal times.
    /// Changed digits receive a staggered transition (left-to-right ordinal
    /// among the affected digits only); Reduce Motion or a far-apart update
    /// (sleep, manual time change, style switch) snaps straight to the new
    /// time instead.
    private func applyTargets(_ targets: [String]) {
        #if DEBUG
        if flipTraceEnabled {
            let stamp = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)
            print(String(format: "[apply %0.3f] targets=%@ presented=%@", stamp, targets.joined(), presentedDigits.joined()))
            fflush(stdout)
        }
        #endif
        if presentedDigits.isEmpty {
            // First appearance (launch or Digital→Flip switch): show the
            // current time immediately. No flip on appearance — style
            // switching stays fully independent of the flip logic (PERF-001
            // path is untouched).
            presentedDigits = targets
            lastUpdate = .now
            return
        }
        guard targets != presentedDigits else { return }

        let now = Date.now
        let elapsed = lastUpdate.map { now.timeIntervalSince($0) } ?? .infinity
        lastUpdate = now

        if reduceMotion || !FlipAnimationLogic.shouldAnimate(secondsBetweenUpdates: elapsed) {
            presentedDigits = targets
            transitions = .init(repeating: nil, count: targets.count)
            return
        }

        // The burst is built atomically from the frozen (presented, target)
        // pair so every transition of one time change shares its from/to
        // values — no stale-`from` ghosts between partial updates. A slot
        // count change (seconds toggled at runtime) produces an empty burst
        // here, so the layout change snaps instead of animating.
        let (burst, nextToken) = FlipAnimationLogic.transitionsFor(
            previous: presentedDigits,
            current: targets,
            tokenSeed: tokenCounter
        )
        transitions = burst
        tokenCounter = nextToken
        presentedDigits = targets
    }

    /// Layout-affecting flips invalidation: a card geometry change while a
    /// flip is running snaps the presentation to the current time rather
    /// than animating across a changing frame. Colors and fonts are
    /// deliberately excluded — those render live mid-flip without moving
    /// the cards. The seconds toggle is included: switching between the
    /// four- and six-card layouts is a pure snap, and after the toggle the
    /// next genuine second transition animates normally.
    private struct FlipLayoutKey: Equatable {
        var timeFontSize: Double
        var cardSpacing: Double
        var includesSeconds: Bool
    }

    var body: some View {
        let width = FlipClockLayout.cardWidth(for: timeFontSize)
        let height = FlipClockLayout.cardHeight(for: timeFontSize)
        let indicatorGap = FlipClockLayout.indicatorGap(for: timeFontSize)
        let indicatorTopInset = FlipClockLayout.indicatorTopInset(for: height)
        let targets = currentDigits
        // Before the first appearance commit the static face already shows
        // the current time; the presentation state only takes over then.
        // The snapshot rule also covers a slot-count change (the seconds
        // toggle): the body is re-evaluated before any `onChange` action
        // can snap the presentation, so a stale four-slot array must never
        // be rendered into the six-slot layout here (see
        // `FlipAnimationLogic.presentationSnapshot`).
        let presented = FlipAnimationLogic.presentationSnapshot(presented: presentedDigits, targets: targets)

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
                digitPair(base: 0, presented: presented, width: width, height: height)
                FlipColon(
                    width: FlipClockLayout.colonWidth(for: timeFontSize),
                    dotSize: FlipClockLayout.colonDotSize(for: timeFontSize),
                    color: digitColor
                )
                digitPair(base: 2, presented: presented, width: width, height: height)
                if seconds != nil {
                    FlipColon(
                        width: FlipClockLayout.colonWidth(for: timeFontSize),
                        dotSize: FlipClockLayout.colonDotSize(for: timeFontSize),
                        color: digitColor
                    )
                    digitPair(base: 4, presented: presented, width: width, height: height)
                }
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
        .accessibilityLabel(accessibilityTime)
        .onAppear { applyTargets(targets) }
        .onChange(of: currentDigits) { _, newValue in applyTargets(newValue) }
        .onChange(of: reduceMotion) { _, isOn in
            // Turning Reduce Motion on snaps every running flip instantly;
            // turning it off needs no action, the next natural minute
            // transition animates again.
            if isOn { applyTargets(currentDigits) }
        }
        .onChange(of: FlipLayoutKey(timeFontSize: timeFontSize, cardSpacing: cardSpacing, includesSeconds: seconds != nil)) { _, _ in
            // Card geometry changed (font-size or spacing slider, or the
            // seconds toggle): land the presentation on the current face
            // with the new metrics.
            presentedDigits = currentDigits
            transitions = .init(repeating: nil, count: currentDigits.count)
            lastUpdate = .now
        }
    }

    /// One pair of digit cards at a fixed slot base. The flip presentation
    /// (`AnimatedFlipDigit` + transition token choreography) is shared by
    /// the hour, minute, and second groups — there is no per-group variant.
    @ViewBuilder
    private func digitPair(base: Int, presented: [String], width: CGFloat, height: CGFloat) -> some View {
        AnimatedFlipDigit(digit: presented[base], slot: base, transition: transition(at: base), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette, verticalOffset: digitVerticalOffset)
        AnimatedFlipDigit(digit: presented[base + 1], slot: base + 1, transition: transition(at: base + 1), width: width, height: height, font: digitFont, digitColor: digitColor, palette: palette, verticalOffset: digitVerticalOffset)
    }

    /// The full current time as one coherent accessibility string, including
    /// the seconds when they are displayed, so VoiceOver never announces
    /// digit groups separately.
    private var accessibilityTime: String {
        let time = [hours, minutes, seconds].compactMap { $0 }.joined(separator: ":")
        return meridiem.map { "\(time) \($0)" } ?? time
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

    /// Vertical glyph adjustment; identical to the animated flap so resting
    /// and flipping faces render the digit at the same position.
    let verticalOffset: CGFloat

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
                .offset(y: verticalOffset)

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

    private var cornerRadius: CGFloat { Self.cornerRadius(height: height) }

    /// Shared card corner radius; `FlipDigitFlap` must keep this in sync so
    /// the resting flip face is pixel-identical to the static card.
    nonisolated static func cornerRadius(height: CGFloat) -> CGFloat { height * 0.09 }
}

/// One flip card slot. Without a pending transition — and under Reduce
/// Motion — it renders the unchanged static card face, so the resting and
/// fallback appearance is exactly the pre-animation rendering. Otherwise the
/// slot shows the continuum flip choreography in `FlipDigitFlap`.
struct AnimatedFlipDigit: View {

    /// The settled digit for this slot (the presentation target). Only used
    /// by the static render path; a flipping card draws from its transition.
    let digit: String

    /// The slot index (0..5, left to right), passed through for diagnostics.
    let slot: Int

    /// The per-slot flip instruction, or `nil` for the resting face.
    let transition: FlipTransition?

    let width: CGFloat
    let height: CGFloat
    let font: Font
    let digitColor: Color
    let palette: FlipCardPalette

    /// Vertical glyph adjustment shared by the static and the animated
    /// rendering path (see `FlipClockView.digitVerticalOffset`).
    let verticalOffset: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let transition, !reduceMotion {
            FlipDigitFlap(
                slot: slot,
                transition: transition,
                width: width,
                height: height,
                font: font,
                digitColor: digitColor,
                palette: palette,
                verticalOffset: verticalOffset
            )
            // Identity keyed by the transition token: each flip mounts a
            // fresh `FlipDigitFlap`, so its keyframe animator starts from
            // the resting state (old digit flat, lower flap edge-on). This
            // keeps the OLD digit visible until this card's own animation
            // begins — a replaced transition on a card still resting in
            // its previous end state would otherwise render the new digit
            // for frames before the restarted animator covers it again
            // (the "premature digit update").
            .id(transition.token)
        } else {
            FlipDigitCard(
                digit: digit,
                width: width,
                height: height,
                font: font,
                digitColor: digitColor,
                palette: palette,
                verticalOffset: verticalOffset
            )
        }
    }
}

/// The flip composition of one card, as five clipped layers:
///
/// 1. Static upper half of the target digit — revealed while the upper flap
///    folds away (first segment of the timeline).
/// 2. Static lower half of the previous digit — visible until the lower
///    flap covers it.
/// 3. Upper flap: the previous digit's upper half, pivoting at its bottom
///    edge (the seam), folding 0° → +90° — away from the viewer, so its
///    projection shrinks into the card and the target's upper half is
///    revealed progressively during the movement, without ever spilling
///    beyond the card silhouette.
/// 4. Lower flap: the target digit's lower half, pivoting at its top edge
///    (the seam), unfolding -90° → 0° into place over the old lower half,
///    likewise rotating away from the viewer.
/// 5. The thin dividing line across the seam, identical to the static card.
///
/// The choreography is one continuous overlapping timeline: the lower flap
/// starts unfolding (~45 %) while the upper flap is still folding (until
/// ~55 %), so the card never rests mid-flip — the upper fold drops onto
/// the seam exactly as the lower flap unfolds beneath it. No flap rotates
/// past 90°, so no mirrored back face exists. Each half renders its digit
/// once at full card height and clips to its region, which guarantees both
/// halves reassemble into exactly one glyph — no duplicate or misaligned
/// digits. The end state is visually identical to `FlipDigitCard`. Card
/// identity is keyed to the transition token in `AnimatedFlipDigit`, so
/// every flip mounts a fresh instance: its animator starts from the
/// resting state (old digit flat, new digit hidden beneath the upper flap
/// and edge-on lower flap) and no completion callbacks or cleanup timers
/// are needed to reach the settled face.
///
/// The flaps rotate away from the viewer on purpose: with the effective
/// perspective their toward-viewer projection is magnified mid-flap and
/// spills far beyond the card silhouette (measured via a snapshot
/// diagnostic of this exact composition). The away-direction keeps the
/// whole flip contained in the card geometry, and `rotation3DEffect` does
/// not affect SwiftUI layout size, so the window and the anchor stay fixed.
/// No composite-level clipping is needed.
private struct FlipDigitFlap: View {

    let slot: Int
    let transition: FlipTransition
    let width: CGFloat
    let height: CGFloat
    let font: Font
    let digitColor: Color
    let palette: FlipCardPalette
    let verticalOffset: CGFloat

    /// Local trigger for the keyframe animator: fires exactly once per flip.
    /// The view identity is keyed to the transition token (see
    /// `AnimatedFlipDigit`), so `@State` — including this trigger — resets
    /// when a new transition lands on the card; `.onAppear` then starts the
    /// animation from the resting state.
    @State private var animationToken: UInt64 = 0

    var body: some View {
        // IMPORTANT: `keyframeAnimator` wraps its *receiver view* as the
        // base (the `PlaceholderContentView<Self>` of the content closure).
        // Called unqualified it would wrap `self`, so building the base's
        // view list would re-enter this very body → infinite
        // `_makeViewList` recursion (stack overflow). The base must
        // therefore be an explicit, finite view (`Color.clear`); the
        // content closure replaces it with the flip composite.
        Color.clear
            .keyframeAnimator(initialValue: FlipProgress(), trigger: animationToken) { _, progress in
                flipComposite(progress)
            } keyframes: { _ in
                KeyframeTrack(\.topAngle) {
                    // Stagger: hold the resting face until this card's turn.
                    // A 1 ms floor prevents a zero-duration segment for the
                    // first affected digit (delay 0); visually identical to
                    // no pause.
                    LinearKeyframe(0, duration: max(transition.delay, 0.001))
                    // Fold away 0° → +90°, accelerating into the seam.
                    LinearKeyframe(90, duration: FlipAnimationTiming.topDuration, timingCurve: .easeIn)
                    // Hold edge-on until the timeline end; the flap is
                    // invisible there, keeping the track well-formed.
                    LinearKeyframe(90, duration: FlipAnimationTiming.topTailDuration)
                }
                KeyframeTrack(\.bottomAngle) {
                    // Edge-on (behind the card plane) through the stagger
                    // delay AND the pre-overlap stretch of the upper flap's
                    // run — the lower flap starts only at ~45 %, so no new
                    // digit can appear before its own movement.
                    LinearKeyframe(-90, duration: max(transition.delay + FlipAnimationTiming.bottomStart, 0.001))
                    // Unfold −90° → 0°: fast start, soft landing.
                    LinearKeyframe(0, duration: FlipAnimationTiming.bottomDuration, timingCurve: .easeOut)
                }
            }
            .onAppear { animationToken &+= 1 }
    }

    /// The decorated flip composite. `nonisolated` matches the animator's
    /// `@Sendable` content closure; it reads only the immutable view
    /// properties (same context as `FlipFlapLayers`' nonisolated init).
    nonisolated private func flipComposite(_ progress: FlipProgress) -> some View {
        FlipFlapLayers(
            slot: slot,
            transition: transition,
            width: width,
            height: height,
            font: font,
            digitColor: digitColor,
            palette: palette,
            verticalOffset: verticalOffset,
            progress: progress
        )
        .frame(width: width, height: height, alignment: .top)
        .overlay(
            RoundedRectangle(cornerRadius: FlipDigitCard.cornerRadius(height: height), style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }
}

/// The card layers at a given animated flip progress; the content view the
/// keyframe animator drives. `nonisolated init` keeps the animator's
/// `@Sendable` content closure constructible while the (MainActor) body
/// still owns the rendering.
private struct FlipFlapLayers: View {

    let slot: Int
    let transition: FlipTransition
    let width: CGFloat
    let height: CGFloat
    let font: Font
    let digitColor: Color
    let palette: FlipCardPalette
    let verticalOffset: CGFloat
    let progress: FlipProgress

    nonisolated init(
        slot: Int,
        transition: FlipTransition,
        width: CGFloat,
        height: CGFloat,
        font: Font,
        digitColor: Color,
        palette: FlipCardPalette,
        verticalOffset: CGFloat,
        progress: FlipProgress
    ) {
        self.slot = slot
        self.transition = transition
        self.width = width
        self.height = height
        self.font = font
        self.digitColor = digitColor
        self.palette = palette
        self.verticalOffset = verticalOffset
        self.progress = progress

        #if DEBUG
        if flipTraceEnabled {
            let stamp = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)
            print(String(format: "[flip %0.3f] slot=%d token=%llu from=%@ to=%@ top=%.2f bottom=%.2f", stamp, slot, transition.token, transition.from, transition.to, progress.topAngle, progress.bottomAngle))
            fflush(stdout)
        }
        #endif
    }

    var body: some View {
        ZStack(alignment: .top) {
            DigitHalf(digit: transition.to, isTop: true, width: width, height: height, font: font, digitColor: digitColor, background: palette.cardTop, verticalOffset: verticalOffset)
            DigitHalf(digit: transition.from, isTop: false, width: width, height: height, font: font, digitColor: digitColor, background: palette.cardBottom, verticalOffset: verticalOffset)
                .offset(y: height / 2)

            DigitHalf(digit: transition.from, isTop: true, width: width, height: height, font: font, digitColor: digitColor, background: palette.cardTop, verticalOffset: verticalOffset)
                .rotation3DEffect(
                    .degrees(progress.topAngle),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .bottom,
                    anchorZ: 0,
                    perspective: FlipAnimationTiming.perspective
                )

            DigitHalf(digit: transition.to, isTop: false, width: width, height: height, font: font, digitColor: digitColor, background: palette.cardBottom, verticalOffset: verticalOffset)
                .offset(y: height / 2)
                .rotation3DEffect(
                    .degrees(progress.bottomAngle),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .top,
                    anchorZ: 0,
                    perspective: FlipAnimationTiming.perspective
                )

            Rectangle()
                .fill(palette.divider)
                .frame(height: 1)
                .position(x: width / 2, y: height / 2)
        }
    }
}

/// One clipped half of a rendered card — background plus digit, no divider
/// and no border (those belong to the card, not the half). The digit renders
/// at full card height once and is clipped to this half by an outer
/// half-height frame, so upper and lower pieces are guaranteed to
/// reassemble into a single undistorted glyph.
/// The full-card rounded silhouette is applied *before* the half clip, which
/// yields rounded outer card corners and straight seam-side corners on every
/// layer, including the rotating flaps.
private struct DigitHalf: View {

    let digit: String
    let isTop: Bool
    let width: CGFloat
    let height: CGFloat
    let font: Font
    let digitColor: Color
    let background: Color

    /// Vertical glyph adjustment; identical to the static card face so the
    /// digit piece that crosses the seam is at the exact same position in
    /// every flap layer (see `FlipClockView.digitVerticalOffset`).
    let verticalOffset: CGFloat

    var body: some View {
        ZStack {
            Rectangle()
                .fill(background)
            Text(digit)
                .font(font)
                .monospacedDigit()
                .foregroundStyle(digitColor)
                .offset(y: verticalOffset)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: FlipDigitCard.cornerRadius(height: height), style: .continuous))
        .frame(width: width, height: height / 2, alignment: isTop ? .top : .bottom)
        .clipped()
    }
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
