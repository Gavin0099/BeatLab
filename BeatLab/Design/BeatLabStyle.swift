import SwiftUI
import UIKit
import BeatLabCore

enum BeatLabStyle {
    static let accent = Color("AccentColor")
    static let canvas = Color("Canvas")
    static let surface = Color("Surface")
    static let ink = Color("Ink")
    static let muted = Color("MutedInk")
    static let line = Color("Separator")
    static let accentSoft = Color("AccentSoft")
    static let onAccent = Color("OnAccent")
    static let success = Color("Success")
    static let successSoft = Color("SuccessSoft")
    static let reward = Color("Reward")
    static let rewardSoft = Color("RewardSoft")
    // HomeHero stays bright in both appearances; its text must stay dark too.
    static let rhythmYellow = Color("HomeHero")
    static let rhythmOnYellow = Color(uiColor: UIColor(named: "Ink")?.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)) ?? .black)
    static let maxWidth: CGFloat = 680
    static let minimumTarget: CGFloat = 44

    enum Semantic {
        static let background = BeatLabStyle.canvas
        static let surface = BeatLabStyle.surface
        static let primaryText = BeatLabStyle.ink
        static let secondaryText = BeatLabStyle.muted
        static let primaryAction = BeatLabStyle.accent
        static let onPrimaryAction = BeatLabStyle.onAccent
        static let reward = BeatLabStyle.reward
        static let success = BeatLabStyle.success
        // Miss is paired with a symbol and explicit text, not color alone.
        static let warning = BeatLabStyle.reward
        static let selected = BeatLabStyle.accentSoft
        static let disabled = BeatLabStyle.muted
        static let leftHand = ConcertStageTheme.leftHand
        static let rightHand = ConcertStageTheme.rightHand
        static let stageBackground = ConcertStageTheme.skyBottom
        static let stageSurface = ConcertStageTheme.surface
        static let stageText = ConcertStageTheme.ink
        static let stageReward = ConcertStageTheme.gold
    }

    enum TypeScale {
        static let display = Font.system(.largeTitle, design: .rounded).bold()
        static let number = Font.system(.largeTitle, design: .rounded).bold()
        static let caption = Font.caption
        static let title = Font.system(.title2, design: .rounded).bold()
        static let action = Font.headline.bold()
        static let secondaryAction = Font.headline
        static let body = Font.subheadline
        static let label = Font.subheadline.weight(.semibold)
    }
    enum Spacing {
        static let compact: CGFloat = 8
        static let regular: CGFloat = 12
        static let content: CGFloat = 16
        static let card: CGFloat = 20
        static let section: CGFloat = 24
    }
    enum Radius {
        static let card: CGFloat = 24
        static let primary: CGFloat = 18
        static let control: CGFloat = 16
    }
}

struct BLCard<Content: View>: View {
    let color: Color
    let content: Content
    init(color: Color = BeatLabStyle.surface, @ViewBuilder content: () -> Content) {
        self.color = color; self.content = content()
    }
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
            .padding(BeatLabStyle.Spacing.card)
            .background(color, in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.card))
    }
}

struct BLPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BLPrimaryButtonBody(configuration: configuration)
    }
}

private struct BLPrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        configuration.label.font(BeatLabStyle.TypeScale.action).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 24)
            .padding(.horizontal, BeatLabStyle.Spacing.content).padding(.vertical, BeatLabStyle.Spacing.content)
            .foregroundStyle(enabled ? BeatLabStyle.onAccent : BeatLabStyle.muted)
            .background(enabled ? BeatLabStyle.accent : BeatLabStyle.accentSoft, in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.primary))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

struct BLSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(BeatLabStyle.TypeScale.secondaryAction).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 22)
            .padding(.horizontal, BeatLabStyle.Spacing.regular).padding(.vertical, BeatLabStyle.Spacing.regular)
            .foregroundStyle(enabled ? BeatLabStyle.accent : BeatLabStyle.muted)
            .background(BeatLabStyle.accentSoft, in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.control))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct BLSectionHeading: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(BeatLabStyle.TypeScale.title).foregroundStyle(BeatLabStyle.ink).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).font(BeatLabStyle.TypeScale.body).foregroundStyle(BeatLabStyle.muted) }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

struct BLPill: View {
    let title: String
    var symbol: String = "music.note"
    var body: some View {
        Label(title, systemImage: symbol).font(BeatLabStyle.TypeScale.label)
            .foregroundStyle(BeatLabStyle.accent).padding(.horizontal, BeatLabStyle.Spacing.regular).padding(.vertical, BeatLabStyle.Spacing.compact)
            .background(BeatLabStyle.accentSoft, in: Capsule())
            .accessibilityElement(children: .combine)
    }
}

struct BLStatusMessage: View {
    let text: String
    var symbol: String = "info.circle.fill"
    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: { Image(systemName: symbol).accessibilityHidden(true) }
        .font(BeatLabStyle.TypeScale.body).foregroundStyle(BeatLabStyle.ink)
        .padding(BeatLabStyle.Spacing.content).frame(maxWidth: .infinity, alignment: .leading)
        .background(BeatLabStyle.accentSoft, in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.control))
        .accessibilityElement(children: .combine)
    }
}

struct BLModePicker: View {
    @EnvironmentObject private var practice: PracticeStore
    var body: some View {
        Picker("顯示模式", selection: Binding(get: { practice.mode }, set: { practice.setMode($0) })) {
            Text("入門").tag(InterfaceMode.beginner)
            Text("標準").tag(InterfaceMode.standard)
        }.pickerStyle(.segmented).accessibilityIdentifier("interfaceMode")
    }
}

struct BLToolbarIcon: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .frame(width: BeatLabStyle.minimumTarget, height: BeatLabStyle.minimumTarget)
            .contentShape(Rectangle())
    }
}

// Compatibility names for the approved homepage. Shared roles have one authority.
enum HomeBrand {
    static let canvas = BeatLabStyle.canvas
    static let surface = BeatLabStyle.surface
    static let hero = Color("HomeHero")
    static let ink = BeatLabStyle.ink
    static let muted = BeatLabStyle.muted
    static let forest = BeatLabStyle.accent
    static let heroInk = Color(red: 32 / 255, green: 62 / 255, blue: 49 / 255)
}

struct HomeAdventureButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BLPrimaryButtonBody(configuration: configuration)
    }
}

/// DRUM-04A shared night-concert design tokens for the drummer stage experience.
/// Home, Metronome, and the formal journey remain on the warm-forest BeatLabStyle;
/// the drummer concert flow (demo, play, pause, result) shares these tokens read-only.
enum ConcertStageTheme {
    static let skyTop = Color(red: 0.05, green: 0.09, blue: 0.16)
    static let skyBottom = Color(red: 0.06, green: 0.14, blue: 0.19)
    static let surface = Color(red: 0.09, green: 0.14, blue: 0.24)
    static let surfaceElevated = Color(red: 0.13, green: 0.21, blue: 0.32)
    static let border = Color(red: 1.0, green: 0.90, blue: 0.62).opacity(0.26)
    static let ink = Color.white
    static let muted = Color.white.opacity(0.74)
    static let leftHand = Color(red: 0.17, green: 0.84, blue: 0.89)
    static let rightHand = Color(red: 1.00, green: 0.53, blue: 0.25)
    static let gold = Color(red: 1.00, green: 0.86, blue: 0.38)
    static let goldInk = Color(red: 0.12, green: 0.11, blue: 0.22)
    static let drumSkin = Color(red: 0.99, green: 0.95, blue: 0.84)
    static let shadowInk = Color(red: 0.08, green: 0.07, blue: 0.14)

    static let backgroundGradient = LinearGradient(
        colors: [skyTop, skyBottom],
        startPoint: .top,
        endPoint: .bottom
    )
}

struct ConcertPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ConcertPrimaryButtonBody(configuration: configuration)
    }
}

private struct ConcertPrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        configuration.label.font(BeatLabStyle.TypeScale.action).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 24)
            .padding(.horizontal, BeatLabStyle.Spacing.content).padding(.vertical, BeatLabStyle.Spacing.content)
            .foregroundStyle(enabled ? ConcertStageTheme.goldInk : ConcertStageTheme.muted)
            .background(enabled ? ConcertStageTheme.gold : ConcertStageTheme.surfaceElevated,
                        in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.primary, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
    }
}

struct ConcertSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(BeatLabStyle.TypeScale.secondaryAction).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 22)
            .padding(.horizontal, BeatLabStyle.Spacing.regular).padding(.vertical, BeatLabStyle.Spacing.regular)
            .foregroundStyle(enabled ? ConcertStageTheme.ink : ConcertStageTheme.muted)
            .background(ConcertStageTheme.surfaceElevated,
                        in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.control, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: BeatLabStyle.Radius.control, style: .continuous)
                .stroke(ConcertStageTheme.border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
