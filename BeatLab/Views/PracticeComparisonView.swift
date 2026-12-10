import SwiftUI
import SpriteKit
import BeatLabCore

struct PracticeComparisonView: View {
    let theme: RunnerTheme
    let exit: () -> Void
    @EnvironmentObject private var practice: PracticeStore
    @EnvironmentObject private var audio: MetronomeAudio
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var appPhase
    @ScaledMetric(relativeTo: .headline) private var feedbackHeight: CGFloat = 44
    @State private var falling = FallingRhythmScene(size: CGSize(width: 340, height: 300))
    @State private var runner = RunnerRhythmScene(size: CGSize(width: 340, height: 180))
    @State private var pressed: Stroke?
    @State private var releaseTask: Task<Void, Never>?
    private var scene: FallingRhythmScene { practice.presentation == .falling ? falling : runner }
    private var feedback: String {
        if practice.phase == .paused { return "休息一下，準備好再繼續" }
        if practice.isResuming, let count = practice.resumeCountdown { return "先聽 \(count) 拍，準備接回來" }
        if let lesson = practice.selected, practice.elapsed < 4 * 60 / Double(lesson.bpm), !practice.isResuming {
            return "先聽 \(min(4,max(1,4-Int(practice.elapsed * Double(lesson.bpm)/60)))) 拍，準備敲"
        }
        if let snapshot = practice.gameSnapshot {
            let missed = snapshot.missed(at: practice.elapsed)
            if let missedTarget = snapshot.targets.last(where: { missed.contains($0.id) }),
               missedTarget.time + snapshot.alignment + TimingSession.matchingWindow > (practice.latestHit?.inputTime ?? 0) {
                return "漏了一拍，接著下一拍"
            }
        }
        if let hit = practice.latestHit {
            return hit.grade == .perfect ? "Perfect · 剛剛好！" : hit.grade == .early ? "早了一點，再跟上" : hit.grade == .late ? "晚了一點，再跟上" : "多打一下，聽下一拍"
        }
        if let snapshot = practice.gameSnapshot, !snapshot.missed(at: practice.elapsed).isEmpty { return "漏了一拍，接著下一拍" }
        return "音符到黃線，就敲一下"
    }
    var body: some View {
        GeometryReader { geometry in
            if let lesson = practice.selected {
                VStack(spacing: practice.presentation == .drummer ? 6 : 10) {
                    if practice.presentation == .drummer {
                        DrummerHUD(lesson: lesson,
                                   lessonNumber: (practice.lessons.firstIndex { $0.id == lesson.id } ?? 2) + 1,
                                   snapshot: practice.gameSnapshot, elapsed: practice.elapsed,
                                   pause: { practice.pause(audio: audio) }, exit: exit)
                            .padding(.horizontal, 12)
                    } else {
                    GameHUD(lesson: lesson, number: (practice.lessons.firstIndex { $0.id == lesson.id } ?? 0) + 1,
                            snapshot: practice.gameSnapshot, elapsed: practice.elapsed, comparison: practice.isComparison,
                            pause: { practice.pause(audio: audio) }, exit: exit)
                    }
                    if practice.presentation == .drummer {
                        DrummerStageView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                    stage.frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityElement(children: .contain).accessibilityIdentifier("rhythmGameStage")
                    Text(feedback).font(textSize.isAccessibilitySize ? .subheadline.bold() : .headline)
                        .multilineTextAlignment(.center).lineLimit(2).frame(maxWidth: .infinity).frame(height: feedbackHeight)
                        .accessibilityIdentifier("jumpCue")
                    HStack(spacing: 12) { pad(.left, lesson: lesson); pad(.right, lesson: lesson) }
                        .frame(height: textSize.isAccessibilitySize ? 116 : 92)
                    }
                }.padding(.horizontal, practice.presentation == .drummer ? 0 : 16)
                    .padding(.top, practice.presentation == .drummer ? 4 : 8)
                    .padding(.bottom, practice.presentation == .drummer ? 6 : 8)
                    .frame(maxWidth: 760).frame(maxWidth: .infinity)
                    .background {
                        if practice.presentation == .drummer {
                            ZStack(alignment: .top) {
                                ConcertStageTheme.backgroundGradient
                                Image("DrummerStageTreehouseBg")
                                    .resizable().scaledToFill()
                                    .frame(width: geometry.size.width, height: geometry.size.height)
                                    .clipped()
                                LinearGradient(colors: [ConcertStageTheme.skyTop.opacity(0.82), .clear],
                                               startPoint: .top, endPoint: .bottom)
                                    .frame(height: 190)
                            }.ignoresSafeArea()
                        }
                        else { BeatLabStyle.canvas }
                    }
                    // While paused the UIKit tap pads and SpriteKit stage must not
                    // take touches or accessibility hits meant for the pause panel.
                    .allowsHitTesting(practice.phase != .paused && !isInitialDrummerPreparation)
                    .accessibilityHidden(practice.phase == .paused || isInitialDrummerPreparation)
                    .overlay {
                        if practice.phase == .paused { pausePanel }
                        else if isInitialDrummerPreparation { preparationPanel }
                    }
            }
        }
        .onAppear { configureScene() }
        .onChange(of: practice.presentation) { _ in configureScene() }
        .onChange(of: reduceMotion) { _ in configureScene() }
        .onChange(of: practice.pressSerial) { _ in
            pressed = practice.pressedStroke; releaseTask?.cancel()
            releaseTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled else { return }; pressed = nil
            }
        }
        .onChange(of: audio.status) { message in
            if practice.phase == .paused, message != nil { practice.cancel(audio: audio, message: "音訊已變更，請重新開始。") }
        }
        .onChange(of: appPhase) { value in
            if value != .active, practice.isActive { practice.cancel(audio: audio, message: "練習已停止，請重新開始。") }
        }
        .onDisappear { releaseTask?.cancel() }
    }
    private func configureScene() {
        for scene in [falling, runner] {
            scene.scaleMode = .resizeFill; scene.reduced = reduceMotion
            scene.snapshot = { [weak practice] in practice?.gameSnapshot }
            scene.elapsed = { [weak practice] in practice?.presentationElapsed(at: PracticeStore.now()) ?? 0 }
        }
    }
    private var stage: some View {
        GeometryReader { g in
            VStack(spacing: 0) {
                if !textSize.isAccessibilitySize {
                EggMissionScene(theme: theme, elapsed: practice.elapsed, accepted: practice.gameSnapshot?.accepted ?? [],
                                presentationElapsed: { practice.presentationElapsed(at: $0) },
                                acceptedAction: practice.gameRoute?.latestAccepted, latestAction: practice.latestHit,
                                route: practice.gameRoute, platformJourney: true)
                    .frame(height: 220)
                    .scaleEffect(min(1, max(0.1, g.size.height * (practice.presentation == .falling ? 0.36 : 0.62) / 220)))
                    .frame(height: g.size.height * (practice.presentation == .falling ? 0.36 : 0.62))
                    .clipped().accessibilityIdentifier("eggMissionScene")
                }
                SpriteView(scene: scene, preferredFramesPerSecond: 60, options: [.allowsTransparency])
                    .background(BeatLabStyle.accentSoft.opacity(0.6))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(practice.presentation == .falling ? "左、右節奏軌道，音符到固定黃線時敲擊" : "音符由右接近，抵達黃線時敲擊")
                    .accessibilityIdentifier("rhythmPlayfield")
            }.clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay(alignment: .topLeading) {
                    if !textSize.isAccessibilitySize { Text(practice.presentation.title).font(.caption.bold()).padding(8)
                        .background(BeatLabStyle.rewardSoft, in: Capsule()).padding(8) }
                }
        }
    }
    private func pad(_ stroke: Stroke, lesson: Lesson) -> some View {
        let both = lesson.pattern.steps.contains(.left)
        let identifier = stroke == .left ? "practiceTapPad.left" : both ? "practiceTapPad.right" : "practiceTapPad"
        return ZStack {
            RoundedRectangle(cornerRadius: 24).fill(stroke == .left ? BeatLabStyle.rhythmYellow : BeatLabStyle.accent)
            RoundedRectangle(cornerRadius: 24).stroke(pressed == stroke ? BeatLabStyle.accent : .clear, lineWidth: 4)
            VStack(spacing: 2) {
                if textSize.isAccessibilitySize {
                    Text(stroke == .left ? "左 L" : "右 R").font(.headline)
                } else {
                    Text(stroke == .left ? "左手" : "右手").font(.headline)
                    Text(stroke == .left ? "L" : "R").font(.system(.headline, design: .rounded).bold())
                }
            }.foregroundStyle(stroke == .left ? BeatLabStyle.rhythmOnYellow : BeatLabStyle.onAccent).allowsHitTesting(false).accessibilityHidden(true)
            TapPad(feedback: feedback, label: stroke == .left ? "左手 L 跟拍區" : "右手 R 跟拍區", identifier: identifier) { time, accessibility in
                practice.tap(at: time, accessibility: accessibility, stroke: stroke)
            }
        }.frame(maxWidth: .infinity).opacity(practice.phase == .paused ? 0.4 : 1)
    }
    private var isInitialDrummerPreparation: Bool {
        practice.presentation == .drummer && practice.phase == .preparing && !practice.isResuming
    }
    private var preparationPanel: some View {
        ZStack {
            ConcertStageTheme.skyTop.opacity(0.95).ignoresSafeArea()
            VStack(spacing: 20) {
                ProgressView("森林音樂會準備中…").tint(ConcertStageTheme.gold)
                Button("取消這次練習", action: exit).buttonStyle(ConcertSecondaryButtonStyle())
            }.padding(24).frame(maxWidth: 480)
                .background(ConcertStageTheme.surface, in: RoundedRectangle(cornerRadius: 22))
        }
    }
    private var pausePanel: some View {
        ZStack {
            if practice.presentation == .drummer {
                ConcertStageTheme.skyTop.opacity(0.95).ignoresSafeArea()
            } else {
                BeatLabStyle.canvas.opacity(0.97).ignoresSafeArea()
            }
            ScrollView {
            VStack(spacing: 16) {
                Text("休息一下").font(.title.bold())
                    .foregroundColor(practice.presentation == .drummer ? ConcertStageTheme.ink : nil)
                Text("已打過的拍點會保留。先聽四拍，再接著敲。").multilineTextAlignment(.center)
                    .foregroundColor(practice.presentation == .drummer ? ConcertStageTheme.muted : nil)
                if practice.presentation == .drummer {
                    Button("繼續", action: { practice.resume(audio: audio) }).buttonStyle(ConcertPrimaryButtonStyle()).accessibilityIdentifier("resumePractice")
                    Button("重新開始", action: restartPractice).buttonStyle(ConcertSecondaryButtonStyle()).accessibilityIdentifier("restartPractice")
                    Button("退出", action: exit).frame(minWidth: 44, minHeight: 44)
                        .foregroundStyle(ConcertStageTheme.ink).accessibilityIdentifier("exitPausedPractice")
                } else {
                    Button("繼續", action: { practice.resume(audio: audio) }).buttonStyle(BLPrimaryButtonStyle()).accessibilityIdentifier("resumePractice")
                    Button("重新開始", action: restartPractice).buttonStyle(BLSecondaryButtonStyle()).accessibilityIdentifier("restartPractice")
                    Button("退出", action: exit).frame(minHeight: 44).accessibilityIdentifier("exitPausedPractice")
                }
            }.padding(24).frame(maxWidth: 480)
                .background {
                    if practice.presentation == .drummer {
                        RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ConcertStageTheme.surface)
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(ConcertStageTheme.border))
                    }
                }.frame(maxWidth: .infinity)
            }
        }.accessibilityIdentifier("practicePaused")
    }
    private func restartPractice() {
        guard let lesson = practice.selected else { return }
        let comparison = practice.isComparison, variant = practice.presentation
        practice.cancel(audio: audio)
        if !comparison, variant == .drummer { practice.startDrummerLesson(lesson, audio: audio, includeDemo: false); return }
        if comparison, variant == .drummer { practice.startComparison(lesson, presentation: .drummer, audio: audio); return }
        #if DEBUG
        if comparison { practice.startComparison(lesson, presentation: variant, audio: audio); return }
        #endif
        practice.start(lesson, audio: audio, eggMission: true)
    }

}
