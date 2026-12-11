import XCTest
import SwiftUI
import UIKit
@testable import BeatLab

@MainActor
final class DesignFoundationTests: XCTestCase {
    private func rgba(_ color: Color, _ style: UIUserInterfaceStyle) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
        let resolved = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(resolved.getRed(&r, green: &g, blue: &b, alpha: &a))
        return (r, g, b, a)
    }
    private func contrast(_ foreground: Color, _ background: Color, _ style: UIUserInterfaceStyle) -> CGFloat {
        func luminance(_ c: Color) -> CGFloat {
            let (r, g, b, _) = rgba(c, style)
            func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        }
        let a = luminance(foreground), b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
    func testSemanticRolesResolveAndTextPairsMeetContrast() {
        let roles: [Color] = [BeatLabStyle.Semantic.background, BeatLabStyle.Semantic.surface,
            BeatLabStyle.Semantic.primaryText, BeatLabStyle.Semantic.secondaryText,
            BeatLabStyle.Semantic.primaryAction, BeatLabStyle.Semantic.onPrimaryAction,
            BeatLabStyle.Semantic.reward, BeatLabStyle.Semantic.success, BeatLabStyle.Semantic.warning,
            BeatLabStyle.Semantic.selected, BeatLabStyle.Semantic.disabled, BeatLabStyle.Semantic.leftHand,
            BeatLabStyle.Semantic.rightHand, BeatLabStyle.Semantic.stageBackground,
            BeatLabStyle.Semantic.stageSurface, BeatLabStyle.Semantic.stageText, BeatLabStyle.Semantic.stageReward]
        let pairs: [(Color, Color)] = [
            (BeatLabStyle.ink, BeatLabStyle.canvas), (BeatLabStyle.ink, BeatLabStyle.surface),
            (BeatLabStyle.muted, BeatLabStyle.canvas), (BeatLabStyle.muted, BeatLabStyle.surface),
            (BeatLabStyle.onAccent, BeatLabStyle.accent), (BeatLabStyle.accent, BeatLabStyle.accentSoft),
            (BeatLabStyle.ink, BeatLabStyle.accentSoft), (BeatLabStyle.ink, BeatLabStyle.successSoft),
            (BeatLabStyle.ink, BeatLabStyle.rewardSoft), (ConcertStageTheme.ink, ConcertStageTheme.surface),
            (ConcertStageTheme.ink, ConcertStageTheme.skyBottom), (ConcertStageTheme.goldInk, ConcertStageTheme.gold)]
        for style in [UIUserInterfaceStyle.light, .dark] {
            for role in roles { XCTAssertGreaterThan(rgba(role, style).3, 0) }
            for (foreground, background) in pairs { XCTAssertGreaterThanOrEqual(contrast(foreground, background, style), 4.5) }
        }
    }
    func testLightColorsAndHomeTwins() {
        let values: [(String, UInt32)] = [("Canvas", 0xF7F3E3), ("HomeCanvas", 0xF7F3E3),
            ("Surface", 0xFFFFFF), ("HomeSurface", 0xFFFFFF), ("AccentColor", 0x245740),
            ("HomeForest", 0x245740), ("MutedInk", 0x405B50), ("HomeMuted", 0x405B50), ("AccentSoft", 0xE4EDE5)]
        for (name, hex) in values {
            let (r, g, b, a) = rgba(Color(name), .light)
            XCTAssertEqual(r, CGFloat((hex >> 16) & 255) / 255, accuracy: 0.001, name)
            XCTAssertEqual(g, CGFloat((hex >> 8) & 255) / 255, accuracy: 0.001, name)
            XCTAssertEqual(b, CGFloat(hex & 255) / 255, accuracy: 0.001, name)
            XCTAssertEqual(a, 1, accuracy: 0.001, name)
        }
        for (a, b) in [("Canvas", "HomeCanvas"), ("Surface", "HomeSurface"), ("AccentColor", "HomeForest"), ("MutedInk", "HomeMuted")] {
            for style in [UIUserInterfaceStyle.light, .dark] {
                let x = rgba(Color(a), style), y = rgba(Color(b), style)
                XCTAssertEqual(x.0, y.0, accuracy: 0.001); XCTAssertEqual(x.1, y.1, accuracy: 0.001)
                XCTAssertEqual(x.2, y.2, accuracy: 0.001); XCTAssertEqual(x.3, y.3, accuracy: 0.001)
            }
        }
    }
    // ImageRenderer does not draw ScrollView content, so the gallery lays the
    // components out in a plain stack (BLScreen itself is covered by previews).
    private func gallery() -> some View {
        VStack(alignment: .leading, spacing: BeatLabStyle.Spacing.section) {
            ForEach([BLFeedbackBanner.Kind.success, .miss, .info, .reward], id: \.self) { kind in
                BLFeedbackBanner(kind: kind, title: "節拍", message: "繼續練習")
            }
            BLLessonRow(number: 1, title: "第一關", subtitle: "跟著節拍", state: .done, thumbnail: Image(systemName: "music.note"))
            BLLessonRow(number: 2, title: "第二關", subtitle: "準備", state: .next)
            BLLessonRow(number: 3, title: "第三關", subtitle: "等待", state: .locked)
            BLStatChip(title: "星星 3")
            BLProgressBadge(title: "森林樂團 2/4", theme: .stage)
            BLStageCard { Text("舞台結果") }
            Spacer(minLength: 0)
        }
        .padding(BeatLabStyle.Spacing.content)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(BeatLabStyle.Semantic.background)
        .blPinnedActionBar { Button("開始") {}.buttonStyle(BLPrimaryButtonStyle()) }
    }
    func testComponentsRenderAtLargeAndAccessibility5() {
        for size in [DynamicTypeSize.large, .accessibility5] {
            let renderer = ImageRenderer(content: gallery().environment(\.dynamicTypeSize, size).frame(width: 390, height: 1600))
            XCTAssertNotNil(renderer.uiImage)
        }
    }
    func testRenderComponentGallery() throws {
        guard let dir = ProcessInfo.processInfo.environment["DRUM08_GALLERY_DIR"], !dir.isEmpty else { throw XCTSkip("DRUM08_GALLERY_DIR is not set") }
        for (name, scheme, size) in [("light", ColorScheme.light, DynamicTypeSize.large), ("dark", .dark, .large), ("accessibility5", .light, .accessibility5)] {
            let renderer = ImageRenderer(content: gallery().environment(\.colorScheme, scheme).environment(\.dynamicTypeSize, size).frame(width: 390, height: 2400))
            let data = try XCTUnwrap(renderer.uiImage?.pngData())
            try data.write(to: URL(fileURLWithPath: dir, isDirectory: true).appendingPathComponent("\(name).png"))
        }
    }
}
