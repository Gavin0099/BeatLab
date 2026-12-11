import SwiftUI
import UIKit
import BeatLabCore

struct GameResultView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var sparkle = false
    let celebration: AnyView
    let title: String
    let summary: TimingSummary
    let stars: Int
    /// DRUM-02 (C), C4 renders: forest friends who joined; nil outside the drummer stage.
    var concertTheme: Bool = false
    var concertFriends: Int? = nil
    var concertJoinedBars: Set<Int>? = nil
    let best: Int
    let comparison: Bool
    let saved: Bool
    let saveFailed: Bool
    let advice: String
    let retry: () -> Void
    let next: (() -> Void)?
    let retrySave: () -> Void
    let discard: () -> Void
    let journey: () -> Void
    var body: some View {
        VStack(spacing: 20) {
            celebration
            Text(title).font(.system(.title, design: .rounded).bold()).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("practiceSummary")
            HStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { index in
                    Image(systemName: index < stars ? "star.fill" : "star")
                        .font(.largeTitle).foregroundStyle(index < stars ? (concertTheme ? ConcertStageTheme.gold : BeatLabStyle.rhythmYellow) : (concertTheme ? ConcertStageTheme.muted : BeatLabStyle.muted))
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel("這次得到 \(stars) 顆星")
                .accessibilityIdentifier("practiceStars")
            if let joinedSet = Self.resolvedJoinedBars(joinedBars: concertJoinedBars, fallbackCount: concertFriends) {
                let count = joinedSet.count
                let allJoined = Self.presentationTier(joinedCount: count) == .fullBand
                Group {
                    if concertTheme {
                        VStack(spacing: 12) {
                            Text("森林樂團 \(count)/4")
                                .font(.headline.bold()).foregroundStyle(ConcertStageTheme.shadowInk)
                                .padding(.horizontal, 14).padding(.vertical, 6)
                                .background(ConcertStageTheme.gold, in: Capsule())
                            Text(Self.concertHeadline(for: joinedSet))
                                .font(.headline).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            if allJoined {
                                Image(systemName: "sparkles")
                                    .font(.title).foregroundStyle(ConcertStageTheme.gold)
                                    .scaleEffect(sparkle && !reduceMotion ? 1.2 : 1)
                                    .accessibilityHidden(true)
                            }
                            if allJoined {
                                Text("全員大合奏！")
                                    .font(.system(.largeTitle, design: .rounded).bold())
                                    .foregroundStyle(ConcertStageTheme.gold)
                                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                                    .accessibilityHidden(true)
                            }
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4), spacing: 12) {
                                friendItems(joinedSet, climax: allJoined)
                            }
                        }.padding(16).frame(maxWidth: .infinity)
                            .background {
                                RoundedRectangle(cornerRadius: 20).fill(ConcertStageTheme.surface)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 20).fill(
                                            LinearGradient(colors: [ConcertStageTheme.gold.opacity(allJoined ? 0.20 : 0), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        )
                                    }
                            }
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(allJoined ? ConcertStageTheme.gold.opacity(0.85) : ConcertStageTheme.border, lineWidth: allJoined ? 2 : 1))
                            .shadow(color: allJoined ? ConcertStageTheme.gold.opacity(0.45) : .clear, radius: 18)
                            .onAppear {
                                if allJoined && !reduceMotion {
                                    withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { sparkle = true }
                                }
                            }
                    } else {
                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                ForEach(ForestBandMember.allCases, id: \.rawValue) { member in
                                    let joined = joinedSet.contains(member.rawValue)
                                    if let uiImage = UIImage(named: Self.friendBadgeAssetName(for: member, joined: joined)) {
                                        ZStack {
                                            Image(uiImage: uiImage).resizable().scaledToFit()
                                            if let instImage = UIImage(named: member.instrumentAssetName) {
                                                Image(uiImage: instImage).resizable().scaledToFit()
                                            }
                                        }
                                        .saturation(joined ? 1 : 0.15).opacity(joined ? 1 : 0.40)
                                        .frame(width: 28, height: 28)
                                    } else {
                                        Image(systemName: joined ? "person.fill" : "person")
                                            .foregroundStyle(joined ? BeatLabStyle.rhythmYellow : BeatLabStyle.muted)
                                    }
                                }
                            }.font(.title2)
                            Text(count == 0 ? "森林朋友還在等你的鼓聲" : "森林朋友 \(count)/4 加入了音樂會")
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("森林朋友 \(count) 位加入了音樂會，共 4 位")
                .accessibilityIdentifier("concertFriends")
            }
            Text(comparison ? "比較試玩 · 星星不保存" : saveFailed ? "成績等待保存" : saved ? (stars > 0 ? "星星已保存 · 最佳 \(best) 星" : "這次已記錄，再挑戰一次") : "這次沒有保存")
                .font(.subheadline).foregroundStyle(concertTheme ? ConcertStageTheme.muted : BeatLabStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack { stats }
                VStack { stats }
            }.padding(concertTheme ? 12 : 16).background(concertTheme ? ConcertStageTheme.surface.opacity(0.55) : BeatLabStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(concertTheme ? ConcertStageTheme.border.opacity(0.5) : Color.clear, lineWidth: 1))
            Text(advice).multilineTextAlignment(.center).font(.headline).fixedSize(horizontal: false, vertical: true)
            if saveFailed {
                primaryButton("重試保存", action: retrySave).accessibilityIdentifier("retryProgressSave")
                Button("不保存，離開結果", action: discard).frame(minHeight: 44).accessibilityIdentifier("discardProgress")
            } else {
                if let next {
                    primaryButton(comparison ? "試玩下一段" : concertTheme ? "下一場音樂會" : "挑戰下一關", action: next).accessibilityIdentifier("nextLesson")
                }
                primaryButton(concertTheme ? "再演奏一次" : "再挑戰一次", action: retry).accessibilityIdentifier("retryLesson")
                secondaryButton("回到關卡", action: journey).accessibilityIdentifier("returnToJourney")
            }
        }.foregroundStyle(concertTheme ? ConcertStageTheme.ink : BeatLabStyle.ink).padding(.vertical, 16)
    }
    static func concertResultTitle(stars: Int, joinedCount: Int, comparison: Bool) -> String {
        if joinedCount == 4 && stars > 0 { return "森林音樂會大合奏成功！" }
        if stars > 0 { return "森林音樂會演出成功！" }
        if comparison && joinedCount > 0 { return "森林音樂會完成！" }
        return "再聽一次，再演奏一次！"
    }

    enum PresentationTier: Int { case zero, one, two, three, fullBand }

    static func presentationTier(joinedCount: Int) -> PresentationTier {
        PresentationTier(rawValue: min(max(joinedCount, 0), 4)) ?? .zero
    }

    static func resolvedJoinedBars(joinedBars: Set<Int>?, fallbackCount: Int?) -> Set<Int>? {
        if let joinedBars { return Set(joinedBars.filter { (0..<ForestBandMember.allCases.count).contains($0) }) }
        if let fallbackCount {
            let count = min(max(fallbackCount, 0), ForestBandMember.allCases.count)
            return Set(0..<count)
        }
        return nil
    }

    static func concertHeadline(for joinedBars: Set<Int>) -> String {
        if joinedBars.isEmpty { return "森林朋友等著和你一起演奏！" }
        if joinedBars.count == ForestBandMember.allCases.count { return "森林樂團全員大合奏完成！" }
        return "太棒了！森林朋友來一起演奏！"
    }

    static func friendBadgeAssetName(for member: ForestBandMember, joined: Bool) -> String {
        joined ? member.happyAssetName : member.baseAssetName
    }

    /// Every friend is shown: joined friends celebrate in colour with their
    /// instrument; friends still waiting stay dimmed with an explicit "等待中"
    /// label (icon + text, never colour alone). At 4/4 the whole band grows and
    /// bounces together (static under Reduce Motion).
    @ViewBuilder private func friendItems(_ joinedSet: Set<Int>, climax: Bool) -> some View {
        ForEach(ForestBandMember.allCases, id: \.rawValue) { member in
            let joined = joinedSet.contains(member.rawValue)
            let assetName = Self.friendBadgeAssetName(for: member, joined: joined)
            let size: CGFloat = climax ? 66 : 54
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(joined ? ConcertStageTheme.surfaceElevated : ConcertStageTheme.shadowInk.opacity(0.5))
                    if let uiImage = UIImage(named: assetName) {
                        ZStack {
                            Image(uiImage: uiImage).resizable().scaledToFit()
                            if joined, let instImage = UIImage(named: member.instrumentAssetName) {
                                Image(uiImage: instImage).resizable().scaledToFit()
                            }
                        }
                        .padding(4)
                        .saturation(joined ? 1 : 0.15)
                        .opacity(joined ? 1 : 0.45)
                    } else {
                        Image(systemName: joined ? "person.fill" : "person")
                            .font(.title2)
                            .foregroundStyle(joined ? ConcertStageTheme.gold : ConcertStageTheme.muted.opacity(0.55))
                    }
                    if joined { Circle().stroke(ConcertStageTheme.gold, lineWidth: climax ? 3 : 2) }
                    else { Circle().stroke(ConcertStageTheme.muted.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
                }
                .frame(width: size, height: size)
                .offset(y: climax && sparkle && !reduceMotion ? (member.rawValue.isMultiple(of: 2) ? -6 : 0) : 0)
                Text(member.displayName).font(.caption.bold())
                    .foregroundStyle(joined ? ConcertStageTheme.gold : ConcertStageTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Label(joined ? member.instrumentLabel : "等待中", systemImage: joined ? "music.note" : "hourglass")
                    .font(.caption2)
                    .foregroundStyle(joined ? ConcertStageTheme.ink : ConcertStageTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        if concertTheme { Button(title, action: action).buttonStyle(ConcertPrimaryButtonStyle()) }
        else { Button(title, action: action).buttonStyle(BLPrimaryButtonStyle()) }
    }
    @ViewBuilder private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        if concertTheme { Button(title, action: action).buttonStyle(ConcertSecondaryButtonStyle()) }
        else { Button(title, action: action).buttonStyle(BLSecondaryButtonStyle()) }
    }
    @ViewBuilder private var stats: some View {
        metric("命中", "\(summary.matched.count)/\(summary.targetCount)")
        metric("漏拍", "\(summary.missedCount)")
        metric("多打", "\(summary.extraCount)")
    }
    private func metric(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(concertTheme ? .headline.bold() : .title2.bold()).monospacedDigit()
            Text(label).font(.subheadline).foregroundStyle(concertTheme ? ConcertStageTheme.muted : BeatLabStyle.muted)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}
