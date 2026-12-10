import SwiftUI
import SpriteKit
import BeatLabCore

/// The native trial uses the same audio transport, matcher and UIKit timestamps.
struct DrummerStageView: View {
    static let missCueText = "接下一拍"
    static func missRecoveryCue(consecutiveMisses: Int) -> String {
        consecutiveMisses <= 1 ? missCueText : "沒關係，接下一拍"
    }
    static func countInBanner(remainingBeats: Int) -> String {
        remainingBeats == 1 ? "換你了！ 1" : "準備好了嗎？ \(remainingBeats)"
    }
    static func consecutiveMisses(in snapshot: RhythmGameSnapshot, elapsed: Double) -> Int {
        let missed = snapshot.missed(at: elapsed)
        let lastMatch = snapshot.hits.last(where: { $0.targetID != nil })?.inputTime ?? -.infinity
        return snapshot.targets.filter {
            missed.contains($0.id) && $0.time + snapshot.alignment + TimingSession.matchingWindow > lastMatch
        }.count
    }
    @EnvironmentObject private var practice: PracticeStore
    @EnvironmentObject private var store: ConfigurationStore
    @EnvironmentObject private var audio: MetronomeAudio
    @State private var haptic = UIImpactFeedbackGenerator(style: .medium)
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var scene = DrummerRhythmScene(size: CGSize(width: 340, height: 450))
    static func countInRemainingBeats(elapsed: Double, bpm: Int) -> Int? {
        guard elapsed.isFinite, elapsed >= 0 else { return nil }
        let beatDuration = 60.0 / Double(max(1, bpm))
        guard elapsed < beatDuration * 4 else { return nil }
        return min(4, max(1, 4 - Int(elapsed / beatDuration)))
    }
    private var cue: String {
        if practice.phase == .demo { return "先聽，等一下換你" }
        if practice.phase == .paused { return "已暫停" }
        if practice.isResuming { return "先聽 \(practice.resumeCountdown ?? 4) 拍" }
        if practice.phase == .playing, let remaining = Self.countInRemainingBeats(elapsed: practice.elapsed, bpm: practice.selected?.bpm ?? 60) { return Self.countInBanner(remainingBeats: remaining) }
        let snapshot = practice.gameSnapshot
        if let snapshot {
            let streak = Self.consecutiveMisses(in: snapshot, elapsed: practice.elapsed)
            if streak > 0 { return Self.missRecoveryCue(consecutiveMisses: streak) }
        }
        switch practice.latestHit?.grade {
        case .perfect: return "Perfect"
        case .early: return "早了一點"
        case .late: return "晚了一點"
        case .extra: return "多按一下"
        case nil: return "換你了！到鼓面就敲"
        }
    }
    private var cueIsJudgement: Bool { ["Perfect", "早了一點", "晚了一點", "多按一下"].contains(cue) }
    var body: some View {
        VStack(spacing: 8) {
        if textSize.isAccessibilitySize {
            Text(cue).font(.subheadline.bold()).multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity)
                .foregroundStyle(ConcertStageTheme.ink).accessibilityIdentifier("jumpCue")
        }
        GeometryReader { proxy in
        ZStack(alignment: .bottom) {
            SpriteView(scene: scene, preferredFramesPerSecond: 60, options: [.allowsTransparency])
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("恐龍鼓手舞台；音符沿左、右軌道抵達固定鼓面時敲擊")
                .accessibilityIdentifier("drummerPlayfield")
            if !textSize.isAccessibilitySize {
            Text(cue).font(.caption.bold()).multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(ConcertStageTheme.surface.opacity(!cueIsJudgement || practice.latestHit == nil ? 0.75 : 0), in: Capsule())
                .frame(maxWidth: .infinity).padding(.bottom, 114)
                // The stage pops each judgement on its lane; this line keeps only
                // listening/miss guidance visible (VoiceOver still reads every cue).
                .foregroundStyle(.white.opacity(practice.latestHit != nil && cueIsJudgement ? 0 : 0.85))
                .shadow(color: .black.opacity(0.6), radius: 2)
                .allowsHitTesting(false)
                .accessibilityIdentifier("jumpCue")
            }
            if practice.phase == .demo {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { demoButtons }
                    VStack(spacing: 4) { demoButtons }
                }.padding(.bottom, 152)
            }
            HStack(spacing: 0) {
                pad(.left)
                pad(.right)
            }.frame(height: DrummerStageLayout(size: proxy.size, showActor: !textSize.isAccessibilitySize).drumTouchHeight)
        }
        .background(ConcertStageTheme.skyTop)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(ConcertStageTheme.border))
        }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("rhythmGameStage")
        .onAppear { configure(); haptic.prepare() }
        .onChange(of: practice.pressSerial) { serial in
            // Felt hit feedback for a judged press; honours the user's vibration setting.
            guard serial > 0, store.configuration.hapticsEnabled, practice.phase == .playing else { return }
            haptic.impactOccurred(intensity: practice.latestHit?.grade == .perfect ? 1 : 0.6); haptic.prepare()
        }
        .onChange(of: reduced) { _ in configure() }
        .onChange(of: textSize) { _ in configure() }
    }
    @ViewBuilder private var demoButtons: some View {
        Button("再聽一次") { practice.replayDrummerDemo(audio: audio) }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(ConcertStageTheme.surfaceElevated, in: Capsule())
            .accessibilityIdentifier("drummer.demo.replay")
        Button("跳過") { practice.skipDrummerDemo(audio: audio) }
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(ConcertStageTheme.surfaceElevated, in: Capsule())
            .accessibilityIdentifier("drummer.demo.skip")
    }
    private func pad(_ stroke: Stroke) -> some View {
        TapPad(feedback: cue, label: stroke == .left ? "左手 L 鼓面" : "右手 R 鼓面",
               identifier: stroke == .left ? "practiceTapPad.left" : "practiceTapPad.right") { time, accessible in
            practice.tap(at: time, accessibility: accessible, stroke: stroke)
        }.frame(maxWidth: .infinity).disabled(practice.phase == .paused)
    }
    private func configure() {
        scene.scaleMode = .resizeFill
        scene.reduced = reduced; scene.showActor = !textSize.isAccessibilitySize
        scene.snapshot = { [weak practice] in practice?.gameSnapshot }
        scene.elapsed = { [weak practice] in practice?.presentationElapsed(at: PracticeStore.now()) ?? 0 }
        scene.pressedStroke = { [weak practice] in practice?.pressedStroke }
        scene.pressSerial = { [weak practice] in practice?.pressSerial ?? 0 }
        scene.isDemo = { [weak practice] in
            guard let practice else { return false }
            return practice.phase == .demo || (practice.phase == .paused && practice.demo != nil && practice.gameSnapshot == nil)
        }
        scene.demo = { [weak practice] in practice?.demo }
        scene.demoTime = { [weak practice] in practice?.demoElapsed ?? 0 }
        scene.concertState = { [weak practice] in
            let progress = DrummerConcertProgress(snapshot: practice?.gameSnapshot, elapsed: practice?.presentationElapsed(at: PracticeStore.now()) ?? 0)
            return (progress.joinedMask, progress.energy)
        }
    }
}

/// Prototype-only HUD: tempo is supporting information, not the visual focus.
struct DrummerHUD: View {
    static func collectionLabel(joinedCount: Int) -> String {
        "森林樂團 \(min(4, max(0, joinedCount)))/4"
    }
    static func conciseFriendCue(friendsJoined: Int, nextFriendName: String?, remaining: Int) -> String {
        if friendsJoined >= 4 { return "森林樂團全員到齊！" }
        if let name = nextFriendName, remaining > 0 { return "再跟上 \(remaining) 拍 · 邀\(name)" }
        return "跟拍邀森林朋友"
    }
    static let songProgressLabel = "曲目進度"
    let lesson: Lesson
    let snapshot: RhythmGameSnapshot?
    let elapsed: Double
    let pause: () -> Void
    let exit: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize
    private var progress: DrummerConcertProgress { DrummerConcertProgress(snapshot: snapshot, elapsed: elapsed) }
    private var friendCue: String {
        Self.conciseFriendCue(friendsJoined: progress.friendsJoined, nextFriendName: progress.nextFriendName,
                              remaining: progress.currentBarRemaining)
    }
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(textSize.isAccessibilitySize ? "第 3 關" : "第 3 關 · 森林音樂會")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("activeLessonNumber")
                Spacer(minLength: 0)
                control("pause.fill", label: "暫停", identifier: "pausePractice", action: pause)
                control("xmark", label: "退出", identifier: "stopPractice", action: exit)
            }
            Group {
                if textSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) { collectionBadge; progressDots }
                        Text(friendCue).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: 6) {
                        collectionBadge; progressDots
                        Text(friendCue).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("森林朋友 \(progress.friendsJoined)/4")
            .accessibilityIdentifier("drummer.friends")
            if textSize.isAccessibilitySize {
                VStack(spacing: 4) {
                    HStack(spacing: 8) { matches; Spacer(minLength: 0); tempo }
                    songProgress
                }
            } else {
                HStack(spacing: 8) { matches; songProgress; tempo }
            }
        }.foregroundStyle(ConcertStageTheme.ink)
    }
    private var matches: some View {
        Text("命中 \(snapshot?.accepted.count ?? 0)/\(snapshot?.targets.count ?? 0)")
            .font(.caption2).monospacedDigit().fixedSize()
            .accessibilityLabel("命中 \(snapshot?.accepted.count ?? 0) / \(snapshot?.targets.count ?? 0)")
            .accessibilityValue("精準連擊 \(snapshot?.perfectStreak(at: elapsed) ?? 0)")
            .accessibilityIdentifier("jumpMatches")
            .foregroundStyle(ConcertStageTheme.muted)
    }
    private var tempo: some View {
        Text("\(lesson.bpm) BPM").font(.caption2).monospacedDigit().fixedSize()
            .foregroundStyle(ConcertStageTheme.muted)
    }
    private var songProgress: some View {
        ProgressView(value: min(1, max(0, elapsed / max(snapshot?.duration ?? 1, 1))))
            .tint(ConcertStageTheme.gold).accessibilityLabel(Self.songProgressLabel)
    }
    private var progressDots: some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { index in
                let joined = progress.joinedBars.contains(index)
                let active = progress.currentBarIndex == index
                Circle()
                    .fill(joined ? ConcertStageTheme.gold : ConcertStageTheme.gold.opacity(active ? 0.4 : 0.12))
                    .overlay(Circle().stroke(ConcertStageTheme.gold.opacity(active || joined ? 1 : 0.35), lineWidth: 1))
                    .frame(width: 8, height: 8)
            }
        }
    }
    private var collectionBadge: some View {
        Text(Self.collectionLabel(joinedCount: progress.friendsJoined))
            .font(.caption2.bold()).fixedSize()
            .padding(.horizontal, 6).padding(.vertical, 3)
            .foregroundStyle(ConcertStageTheme.gold)
            .background(ConcertStageTheme.gold.opacity(0.15), in: Capsule())
    }
    private func control(_ image: String, label: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image).frame(width: 44, height: 44)
                .background(ConcertStageTheme.surfaceElevated.opacity(0.85), in: Circle())
        }.accessibilityLabel(label).accessibilityIdentifier(identifier)
    }

}
