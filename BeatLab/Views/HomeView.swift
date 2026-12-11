import SwiftUI
import BeatLabCore

struct HomeView: View {
    @EnvironmentObject private var store: ConfigurationStore
    @EnvironmentObject private var practice: PracticeStore
    @Environment(\.dynamicTypeSize) private var typeSize
    let openMetronome: () -> Void
    let openPractice: () -> Void

    private var completed: Int {
        practice.lessons.filter { (practice.progress.results[$0.id]?.stars ?? 0) > 0 }.count
    }
    private var allCompleted: Bool { completed > 0 && completed == practice.lessons.count }

    var body: some View {
        BLScreen {
            adventure
            if let notice = practice.notice {
                Text(notice).font(BeatLabStyle.TypeScale.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(BeatLabStyle.Spacing.content)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BeatLabStyle.Semantic.surface, in: RoundedRectangle(cornerRadius: 18))
            }
            chapters
            journey
            metronome
        }
        .foregroundStyle(BeatLabStyle.Semantic.primaryText)
        .tint(BeatLabStyle.Semantic.primaryAction)
        .navigationTitle("拍拍冒險").navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(BeatLabStyle.Semantic.background, for: .navigationBar)
    }

    private var adventure: some View {
        VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.regular) {
            HStack(alignment: .center, spacing: BeatLabStyle.Spacing.regular) {
                VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.compact) {
                    Text(allCompleted ? "十個挑戰，全都做到了！" : "恐龍陪你，找到節奏")
                        .font(BeatLabStyle.TypeScale.caption)
                    Text(allCompleted ? "再出發，更穩一點！" : "拍拍，一起冒險！")
                        .font(BeatLabStyle.TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HomeAdventureArtwork()
                    .frame(width: typeSize.isAccessibilitySize ? 76 : 100, height: 88)
            }
            if let lesson = practice.recommended {
                VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.compact) {
                    Text("第 \(lessonNumber(lesson)) 關 · \(allCompleted ? "再次挑戰" : "今天的冒險")")
                        .font(BeatLabStyle.TypeScale.label)
                    lessonTitle(lesson)
                    Text(lesson.instruction).font(BeatLabStyle.TypeScale.body)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { lessonDetails(lesson) }
                        VStack(alignment: .leading, spacing: 8) { lessonDetails(lesson) }
                    }
                    .font(BeatLabStyle.TypeScale.body)
                    Button { practice.select(lesson); openPractice() } label: {
                        Label(allCompleted ? "再來一次" : "開始冒險", systemImage: "play.fill")
                    }
                    .buttonStyle(BLPrimaryButtonStyle()).disabled(!practice.canPractice)
                    .accessibilityIdentifier("dailyPractice")
                    if !practice.canPractice {
                        Text("課程暫時無法使用，可以先用自由節拍器。")
                            .font(BeatLabStyle.TypeScale.body).fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text("課程暫時無法載入，先用節拍器找到舒服的速度。")
                    .font(BeatLabStyle.TypeScale.body).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(BeatLabStyle.Spacing.content)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BeatLabStyle.Semantic.surface, in: RoundedRectangle(cornerRadius: BeatLabStyle.Radius.card))
    }

    private func lessonNumber(_ lesson: Lesson) -> Int {
        (practice.lessons.firstIndex(where: { $0.id == lesson.id }) ?? 0) + 1
    }
    private func lessonTitle(_ lesson: Lesson) -> some View {
        Text(lesson.shortTitle).font(.system(.title2, design: .rounded).bold())
            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("homeRecommendedLesson")
    }

    @ViewBuilder
    private func lessonDetails(_ lesson: Lesson) -> some View {
        Label("\(lesson.bpm) BPM", systemImage: "metronome")
        Label("\(lesson.bars) 小節", systemImage: "music.note.list")
    }

    /// DRUM-08E adventure map: each chapter shows its representative character
    /// over a forest scene thumbnail (existing assets only). Locked chapters stay
    /// visible but dimmed with a lock icon and text.
    private var chapters: some View {
        let entries = HomeChapter.all.map { chapter -> (HomeChapter, Bool) in
            let first = practice.lessons.indices.contains(chapter.firstLessonIndex) ? practice.lessons[chapter.firstLessonIndex] : nil
            return (chapter, first.map { practice.unlocked($0) } ?? false)
        }
        return VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.regular) {
            Text("冒險地圖").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) { ForEach(entries, id: \.0.number) { HomeChapterCard(chapter: $0.0, unlocked: $0.1) } }
                VStack(spacing: 10) { ForEach(entries, id: \.0.number) { HomeChapterCard(chapter: $0.0, unlocked: $0.1) } }
            }
        }
    }

    private var journey: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack { journeyTitle; Spacer(); journeyCount }
                VStack(alignment: .leading, spacing: 4) { journeyTitle; journeyCount }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                ForEach(Array(practice.lessons.enumerated()), id: \.element.id) { index, lesson in
                    let done = (practice.progress.results[lesson.id]?.stars ?? 0) > 0
                    let current = lesson.id == practice.recommended?.id
                    VStack(spacing: 4) {
                        Image(systemName: done ? "checkmark" : current ? "flag.fill" : "lock.fill")
                            .font(.system(size: 15, weight: .bold))
                        Text("\(index + 1)").font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .foregroundStyle(done || current ? BeatLabStyle.Semantic.onPrimaryAction : BeatLabStyle.Semantic.secondaryText)
                    .background(done || current ? BeatLabStyle.Semantic.primaryAction : BeatLabStyle.Semantic.surface, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("冒險足跡").accessibilityValue("已完成 \(completed) 關，共 \(practice.lessons.count) 關")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { journeyLegend }
                VStack(alignment: .leading, spacing: 4) { journeyLegend }
            }
            .font(BeatLabStyle.TypeScale.caption)
            .foregroundStyle(BeatLabStyle.Semantic.secondaryText)
            if let id = practice.progress.lastLessonID,
               let last = practice.lessons.first(where: { $0.id == id }), practice.unlocked(last) {
                Button { practice.select(last); openPractice() } label: {
                    Label("繼續練習：\(last.shortTitle)", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold)).padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.disabled(!practice.canPractice)
            } else {
                Text("完成一關，就向前一步。").font(.subheadline).foregroundStyle(BeatLabStyle.Semantic.secondaryText)
            }
        }
    }
    @ViewBuilder
    private var journeyLegend: some View {
        Label("已完成", systemImage: "checkmark")
        Label("下一關", systemImage: "flag.fill")
        Label("未解鎖", systemImage: "lock.fill")
    }
    private var journeyTitle: some View { Text("冒險足跡").font(.title3.bold()).accessibilityAddTraits(.isHeader) }
    private var journeyCount: some View {
        Text("\(completed) / \(practice.lessons.count) 關").font(.subheadline.weight(.semibold)).monospacedDigit()
            .foregroundStyle(BeatLabStyle.Semantic.secondaryText)
    }

    private var metronome: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: openMetronome) {
                HStack(spacing: 12) {
                    Image(systemName: "metronome.fill").font(.title2).accessibilityHidden(true)
                    Text("自由節拍器").font(.title3.bold())
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.up.right").font(.headline).accessibilityHidden(true)
                }
                .padding(.vertical, 10).frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("openMetronome")
            ConfigurationSummary(configuration: store.configuration)
                .foregroundStyle(BeatLabStyle.Semantic.secondaryText)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(BeatLabStyle.Semantic.surface, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct HomeChapter: Equatable {
    let number: Int
    let title: String
    let character: String
    let scene: String
    let firstLessonIndex: Int
    let lessonRange: String
    static let all: [HomeChapter] = [
        HomeChapter(number: 1, title: "森林鼓手", character: "HomeDinosaur", scene: "DrummerStageTreehouseBg", firstLessonIndex: 0, lessonRange: "第 1–4 關"),
        HomeChapter(number: 2, title: "叢林節奏探險", character: "BandTriceratopsHappy", scene: "DrummerStageFoliageLeft", firstLessonIndex: 4, lessonRange: "第 5–8 關"),
        HomeChapter(number: 3, title: "森林巨星", character: "BandBrachiosaurusHappy", scene: "DrummerStageFoliageRight", firstLessonIndex: 8, lessonRange: "第 9–10 關"),
    ]
}

struct HomeChapterCard: View {
    let chapter: HomeChapter
    let unlocked: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Image(chapter.scene).resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: 72).clipped()
                Image(chapter.character).resizable().scaledToFit().frame(height: 62)
            }
            .frame(maxWidth: .infinity).frame(height: 72)
            .background(BeatLabStyle.Semantic.primaryAction.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .saturation(unlocked ? 1 : 0.2).opacity(unlocked ? 1 : 0.6)
            // clipped() hides scaledToFill overflow but not its hit area; decorative art must not steal taps.
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            Text("第 \(chapter.number) 章").font(BeatLabStyle.TypeScale.caption).foregroundStyle(BeatLabStyle.Semantic.secondaryText)
            Text(chapter.title).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
            Label(unlocked ? chapter.lessonRange : "未解鎖", systemImage: unlocked ? "map.fill" : "lock.fill")
                .font(BeatLabStyle.TypeScale.caption).foregroundStyle(BeatLabStyle.Semantic.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .background(BeatLabStyle.Semantic.surface, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("第 \(chapter.number) 章 \(chapter.title)，\(unlocked ? chapter.lessonRange : "未解鎖")")
    }
}

/// Decorative artwork uses the existing first chapter character and forest scene.
struct HomeAdventureArtwork: View {
    var body: some View {
        ZStack {
            Image("DrummerStageTreehouseBg").resizable().scaledToFill()
                .frame(width: 100, height: 88).clipped()
            Image("HomeDinosaur").resizable().scaledToFit().padding(4)
        }
        .allowsHitTesting(false)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: BeatLabStyle.Radius.control))
        .accessibilityHidden(true)
    }
}

extension Lesson {
    var shortTitle: String {
        let parts = title.split(separator: " ", maxSplits: 1)
        return parts.count == 2 && Int(parts[0]) != nil ? String(parts[1]) : title
    }
}
