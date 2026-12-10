# DRUM-07 — Drum Academy & Scalable Level Production（300× 內容生產基礎與鼓樂升級）

- **授權基準**：`product-alpha/drummer-stage` HEAD `95c02a8`（Build 26 `0.1.0 (26)`，`2cf807e6-7e46-4579-8e3b-264ea2b7dd48`，TestFlight「本人試玩」`IN_BETA_TESTING`）。
- **產品定位**：讓孩子在組成恐龍樂團的過程中，學會真正能應用於打鼓的節奏能力；未來新增關卡時，不重改遊戲場景、恐龍動畫、音訊引擎與判分程式，改以資料驅動的關卡規格＋音樂素材＋譜面直接組裝。
- **既有 Issue 銜接**：沿用 [Issue #5（Game Quality）](https://github.com/Gavin0099/BeatLab/issues/5)、[Issue #6（DRUM-04J）](https://github.com/Gavin0099/BeatLab/issues/6)、[Issue #7（MUSIC-01）](https://github.com/Gavin0099/BeatLab/issues/7)，不另開平行音樂架構。
- **風險等級**：**L2**（`DRUM-07C` 擴展 `BeatLab/Audio/DrummerBackingTrack.swift` 與 `BeatLab/Audio/MetronomeAudio.swift` 至多 BPM／多小節／多風格，嚴格複用單一 `BLDSP` sample clock，禁止新增第二個節拍時鐘；**零修改** `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Resources/**`、`BeatLab/Assets.xcassets/**`、`ai-governance-framework/**`、`AGENTS.base.md`）。

---

## 本輪執行範圍（Phase 1 + Phase 2 並行，於 Gate 停止）

依 Owner 執行順序與停止條件，本輪先完成 **Phase 1（`DRUM-07A～D` 可擴展多關卡共用基礎）** 與 **Phase 2（`MUSIC-01M3A～M3E` 外部資源評估與以鼓為核心新版盲聽 Gate）**，**停在 M3E 音樂盲聽 Gate 與 Phase 1 工程驗證 Gate**，待 Owner 盲聽選曲並授權後，再進 `DRUM-07E1 + MUSIC-01M4～M5`、十關正式切換（`07E2–H`）與 Build 27 TestFlight 上傳。

### 共用介面契約（於 `DRUM-07A` 凍結）
- `DrummerMusicStyle`（`BeatLab/App/DrummerLevelCatalog.swift`）：`.forestMarch`、`.dinoRock`、`.jungleCarnival`、`.funkGroove`、`.forestAdventure`。
- `DrummerLevelSpec` / `DrummerLevelCatalog.spec(for: Lesson)`：提供 `lessonNumber`、`chapterNumber`、`chapterTitle`、`stageTitle`、`musicStyle`、`skillTag`、`pedagogicalTip`，對 01～10 關逐關映射，並對未來 11～30 關安全 fallback。
- `DrummerBackingTrack` / `MetronomeAudio`（`DRUM-07C`）：
  - `bandStems(sampleRate: Double, bpm: Int = 60, bars: Int = 4, style: DrummerMusicStyle = .forestMarch) -> DrummerBandStems?`
  - `demoSamples(sampleRate: Double, bpm: Int = 60, style: DrummerMusicStyle = .forestMarch) -> [Float]?`
  - `MetronomeAudio.start(..., drummerAccompaniment: Bool = false, drummerBars: Int = 4, drummerStyle: DrummerMusicStyle = .forestMarch)`
  - `MetronomeAudio.playDrummerDemo(steps:stepsPerBeat:bpm:style:)`
  - `MetronomeAudio.playDrummerFinale(mask:bpm:style:)`
- `DrummerConcertProgress`（`DRUM-07B`）：以 4 位樂團夥伴對應任意小節數（4 小節為每小節 1 隻；8 小節為每 2 小節 1 隻，維持 ceil 75% 門檻不變）。
- `PracticeStore`（`DRUM-07B`）：新增 `startDrummerLesson(_ lesson: Lesson, audio: MetronomeAudio, includeDemo: Bool = true)` 讓正式十關皆可於共用鼓手舞台遊玩並走真實存檔／星星／解鎖，同時保留既有關卡比較與既有測試契約。

### 平行工作包與嚴格檔案邊界

| 階段 | Slice | 風險 | 執行者 | Allowed Files |
| --- | --- | --- | --- | --- |
| 前置 | **DRUM-07A** | L1 | Orchestrator | `docs/slices/DRUM-07.md`, `BeatLab.xcodeproj/project.pbxproj`, `BeatLab/App/DrummerLevelCatalog.swift` (stub), `BeatLabTests/DrummerScalableFoundationTests.swift` (stub) |
| Phase 1 | **DRUM-07C** | **L2** | Codex (`wt-07c`) | `BeatLab/Audio/DrummerBackingTrack.swift`, `BeatLab/Audio/MetronomeAudio.swift`, `BeatLabTests/DrummerStemMixTests.swift`, `BeatLabTests/DrummerAccompanimentTests.swift` |
| Phase 1 | **DRUM-07B** | L1 | Codex (`wt-07b`) | `BeatLab/App/DrummerConcertProgress.swift`, `BeatLab/App/PracticeStore.swift`, `BeatLab/Views/DrummerStageView.swift`, `BeatLab/Views/PracticeComparisonView.swift`, `BeatLabTests/DrummerConcertProgressTests.swift` |
| Phase 1 | **DRUM-07D** | L1 | Codex (`wt-07d`) | `BeatLab/App/DrummerLevelCatalog.swift`, `BeatLabTests/DrummerScalableFoundationTests.swift` |
| Phase 2 | **MUSIC-01M3A+D** | L0 | Codex (`wt-m3ad`) | `music-pack/MUSIC-01/m3_drum_upgrade/repo_skill_evaluation_matrix.md`, `music-pack/MUSIC-01/m3_drum_upgrade/real_drummer_groove_analysis.md`, `music-pack/MUSIC-01/m3_drum_upgrade/drum_rudiments_curriculum_map.json` |
| Phase 2 | **MUSIC-01M3B+C+E** | L0 | Codex (`wt-m3bce`) | `music-pack/MUSIC-01/m3_drum_upgrade/DrumFirstSynth.swift`, `music-pack/MUSIC-01/m3_drum_upgrade/compose_drum_first_styles.py`, `music-pack/MUSIC-01/m3_drum_upgrade/build_and_verify_m3e.py` 與產出 WAV／MIDI／驗證報告 |

## 保護邊界與停止條件（Hard Gates）
- **0 diff 保護範圍**：`Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Resources/**`、`BeatLab/Assets.xcassets/**`、`ai-governance-framework/**`、`AGENTS.base.md`。
- **禁止事項**：不另建第二節拍時鐘、不把微時序偏移導入判分目標網格、不將 GPL 或未審核第三方音色打包進 iOS App、不啟動付費 API、未經 Owner 授權不上傳 Build 27 TestFlight、不提前開啟 `DRUM-07E1～K` 或 `MUSIC-01M4～M8`。

## Phase 1（`DRUM-07A～D`）＋ Phase 2（`MUSIC-01M3A～M3E`）整合驗證結果（2026-12-10）

- **Phase 1 共用多關卡基礎（`DRUM-07A` `ffecb94` ＋ `07B`／`07C`／`07D` 三路平行 Codex 零衝突整併）**：
  - `DRUM-07C`（L2）：`DrummerBackingTrack`、`DrummerStemMixer` 與 `MetronomeAudio` 已解除 60 BPM／4 小節硬上限，支援 30–240 BPM（實測 60／65／70／75 BPM）、4／8 小節與 5 種獨立調性之鼓樂風格（`.forestMarch` C 大調、`.dinoRock` G 大調、`.jungleCarnival` F 大調、`.funkGroove` D 大調、`.forestAdventure` A 大調），全部 16 組遮罩嚴格線性疊加且峰值 `<= 0.19` 零削峰，嚴格複用單一 `BLDSP` sample clock（零第二時鐘）。
  - `DRUM-07B`（L1）：`DrummerConcertProgress` 支援任意小節數映射 4 位夥伴（4 小節與 8 小節實測通過，75% ceil 規則不變）；`PracticeStore` 新增 `startDrummerLesson(_:audio:includeDemo:)` 讓正式 01～10 關皆可於共用恐龍舞台進行真實星星／解鎖／存檔；`DrummerHUD` 動態呈現各關卡編號與舞台名稱。
  - `DRUM-07D`（L1）：`DrummerLevelCatalog` 完成全部 10 關資料驅動映射（三章節、曲風、技巧標籤、教學提示）與 11～30 關安全 fallback，並新增 `DrummerScalableFoundationTests`。
- **Phase 2 外部研究與新版以鼓為核心盲聽 Gate（`MUSIC-01M3A～M3E` 兩路平行 Codex 零衝突整併）**：
  - `M3A + M3D`：`music-pack/MUSIC-01/m3_drum_upgrade/repo_skill_evaluation_matrix.md`（10 項外部 Repo／Skill 授權與 App Store 風險矩陣）、`real_drummer_groove_analysis.md`（鼓為核心頻段分工、力度表與「微時序只限伴奏、判分目標嚴格定量網格」邊界）、`drum_rudiments_curriculum_map.json`（1～30 關七章節教學路線）。
  - `M3B + M3C + M3E`：原創零第三方樣本物理建模引擎 `DrumFirstSynth.swift`（Apple M4 渲染單首 16s 5 分軌約 `0.15 s`）、3 首原創以鼓為核心風格（`forest_march`、`dino_rock`、`jungle_carnival`）4 小節與 8 小節 MIDI＋multi-BPM 變體，以及與 **Build 26 實機伴奏基準** 等響度對齊（`-18.00 dBFS RMS`、全 16 組遮罩零削峰、循環接點零跳動）之匿名四軌盲聽包 `music-pack/MUSIC-01/m3_drum_upgrade/blind_gate/M3E_Track_01..04.wav`（`m3e_verification_report.json` **`PASS`**，解答密封於 `SEALED_ANSWER_KEY.json`）。
- **全套自動化回歸（`TestResults/DRUM-07-P1/`）**：
  - `BeatLabCore`（`swift test`）：**59 / 59 PASS**
  - 全套無負載 `BeatLabTests`：**213 / 213 PASS**（0 failures，涵蓋 `DrummerScalableFoundationTests` 4/4、`DrummerStemMixTests` 7/7、`DrummerAccompanimentTests` 8/8、`DrummerConcertProgressTests` 8/8 與全部既有回歸）
  - 鼓手 UI 測試（`PracticeUITests`）：**3 / 3 PASS**
  - 受保護路徑稽核（`Sources/`、`BeatLab/Resources/`、`BeatLab/Assets.xcassets/`、`ai-governance-framework/`、`AGENTS.base.md`）：**0 diff**。
- **嚴格停於 Owner Gate（HOLD）**：
  - `MUSIC-01M3E` 人工盲聽選曲（待 Owner 於 Issue #7 試聽 `M3E_Track_01..04` 後決策）
  - `DRUM-07E1～K`、`MUSIC-01M4～M8`、Build 27 TestFlight 上傳皆維持 **HOLD**（尚未啟用正式十關 UI 切換，待 Owner 指示）。

Status：AWAITING_OWNER_M3E_BLIND_GATE_AND_PHASE1_REVIEW（Phase 1 DRUM-07A–D 工程全綠 59+213+3 PASS、Phase 2 MUSIC-01M3A–E 完成並產出新版鼓樂盲聽包；M4–M8 與 DRUM-07E1–K 維持 HOLD）
