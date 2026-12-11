import SwiftUI

/// Tool-page scaffold. The additional clearance is for the floating system tab bar;
/// safeAreaInset separately accounts for a pinned action and the device safe area.
struct BLScreen<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.section) { content }
                .frame(maxWidth: BeatLabStyle.maxWidth, alignment: .leading)
                .padding(.horizontal, BeatLabStyle.Spacing.content)
                .padding(.top, BeatLabStyle.Spacing.content)
                .padding(.bottom, 80 + BeatLabStyle.Spacing.content)
                .frame(maxWidth: .infinity)
        }
        .background(BeatLabStyle.Semantic.background.ignoresSafeArea())
    }
}

private struct BLPinnedActionBar<Bar: View>: ViewModifier {
    let bar: Bar
    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            bar.frame(maxWidth: BeatLabStyle.maxWidth)
                .padding(BeatLabStyle.Spacing.content)
                .frame(maxWidth: .infinity)
                .background(BeatLabStyle.Semantic.surface)
        }
    }
}
extension View {
    func blPinnedActionBar<Bar: View>(@ViewBuilder content: () -> Bar) -> some View {
        modifier(BLPinnedActionBar(bar: content()))
    }
}

struct BLFeedbackBanner: View {
    enum Kind {
        case success, miss, info, reward
        var symbol: String {
            switch self { case .success: return "checkmark.circle.fill"; case .miss: return "exclamationmark.circle.fill"; case .info: return "info.circle.fill"; case .reward: return "star.fill" }
        }
        var label: String {
            switch self { case .success: return "成功"; case .miss: return "未命中"; case .info: return "資訊"; case .reward: return "獎勵" }
        }
        var background: Color {
            switch self { case .success: return BeatLabStyle.successSoft; case .miss, .reward: return BeatLabStyle.rewardSoft; case .info: return BeatLabStyle.accentSoft }
        }
    }
    let kind: Kind
    let title: String
    let message: String
    var body: some View {
        BLCard(color: kind.background) {
            HStack(alignment: .top, spacing: BeatLabStyle.Spacing.regular) {
                Image(systemName: kind.symbol).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.compact) {
                    Text("\(kind.label)：\(title)").font(BeatLabStyle.TypeScale.label)
                    Text(message).font(BeatLabStyle.TypeScale.body)
                }
            }.foregroundStyle(BeatLabStyle.Semantic.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
        }
    }
}

struct BLLessonRow: View {
    enum State {
        case done, next, locked
        var label: String { switch self { case .done: return "已完成"; case .next: return "下一關"; case .locked: return "未解鎖" } }
        var symbol: String { switch self { case .done: return "checkmark.circle.fill"; case .next: return "play.circle.fill"; case .locked: return "lock.fill" } }
    }
    let number: Int
    let title: String
    let subtitle: String
    let state: State
    var thumbnail: Image? = nil
    var body: some View {
        BLCard {
            HStack(alignment: .center, spacing: BeatLabStyle.Spacing.regular) {
                if let thumbnail { thumbnail.resizable().scaledToFit().frame(width: 44, height: 44).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.compact) {
                    Text("\(number). \(title)").font(BeatLabStyle.TypeScale.label)
                    Text(subtitle).font(BeatLabStyle.TypeScale.body).foregroundStyle(BeatLabStyle.Semantic.secondaryText)
                    Label(state.label, systemImage: state.symbol).font(BeatLabStyle.TypeScale.caption)
                }
                Spacer(minLength: 0)
            }.foregroundStyle(BeatLabStyle.Semantic.primaryText)
                .frame(minHeight: BeatLabStyle.minimumTarget)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
        }
    }
}

enum BLComponentTheme { case tool, stage }

struct BLStatChip: View {
    let title: String
    var symbol: String = "star.fill"
    var theme: BLComponentTheme = .tool
    var body: some View {
        Label(title, systemImage: symbol).font(BeatLabStyle.TypeScale.label)
            .foregroundStyle(theme == .tool ? BeatLabStyle.Semantic.primaryText : ConcertStageTheme.ink)
            .padding(.horizontal, BeatLabStyle.Spacing.regular)
            .padding(.vertical, BeatLabStyle.Spacing.compact)
            .frame(minHeight: BeatLabStyle.minimumTarget)
            .background(theme == .tool ? BeatLabStyle.Semantic.surface : ConcertStageTheme.surface, in: Capsule())
            .accessibilityElement(children: .combine)
    }
}

struct BLProgressBadge: View {
    let title: String
    var symbol: String = "person.2.fill"
    var theme: BLComponentTheme = .tool
    var body: some View { BLStatChip(title: title, symbol: symbol, theme: theme) }
}

struct BLStageCard<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        BLCard(color: BeatLabStyle.Semantic.stageSurface) { content.foregroundStyle(BeatLabStyle.Semantic.stageText) }
    }
}

#Preview("Screen and pinned action") {
    BLScreen { Text("工具頁"); Text("內容") }
        .blPinnedActionBar { Button("開始") {}.buttonStyle(BLPrimaryButtonStyle()) }
}
#Preview("Feedback") { BLFeedbackBanner(kind: .miss, title: "再試一次", message: "跟著節拍") }
#Preview("Lesson") { BLLessonRow(number: 1, title: "第一關", subtitle: "跟著節拍", state: .next) }
#Preview("Stat") { BLStatChip(title: "星星 3") }
#Preview("Progress") { BLProgressBadge(title: "森林樂團 2/4") }
#Preview("Stage") { BLStageCard { Text("舞台") }.padding().background(ConcertStageTheme.skyBottom) }
