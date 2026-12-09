# DRUM-04 — 鼓手舞台完整體驗打磨（Game Experience Polish）

## 決策與基準

2026-12-09 owner 已實際試玩 TestFlight Build 18（`0.1.0 (18)`，凍結 commit `b486d2c`），確認 DRUM-03 六部件骨架恐龍方向比之前明顯改善，並授權進行 **DRUM-04**，解決 Build 18 的兩項核心問題：
1. **UI/UX 拼接感**：外層淺色工具介面與內層深色夜間舞台割裂；首頁／節拍器／正式選關維持溫暖森林品牌，但鼓手遊戲（準備／示範／演奏／暫停／結算）改採統一的沉浸式夜間森林音樂會視覺語言。
2. **缺少音樂伴奏**：Build 18 僅有節拍器 click 與左右鼓聲，尚未接入音樂伴奏。查核確認既有 C DSP 核心已內建 `BLDSPSetPracticeBed`（取樣鎖定同一個 `RenderKernel`，支援 16 秒 4 小節 60 BPM、自動跟隨暫停與 4 拍續播、峰值保護 `<= 0.20f`），因此可重用既有音訊管線，**不動 `Sources/BeatLabCore` 與 `Sources/BeatLabDSP`**。

## 嚴格非目標（Forbidden）

- 不擴充其他九關；不改動正式課程譜面（`lessons.json`）、匹配窗、判分公式、星星門檻、解鎖與 `ProgressRepository` 存檔機制。
- 不修改 `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、治理框架、不新增付費 API 或新恐龍角色素材。
- 不開放公開 TestFlight、不新增其他測試帳號、不送審 App Store。
- 不以自動測試或模擬器截圖宣告「更好玩」（保留 Issue #5 Experience Gate / GX-05 真人比較）。

## Slice 切分與檔案權責矩陣

Orchestrator（Antigravity）先於 `DRUM-04A` 凍結 Build 18、共用設計 tokens（`ConcertStageTheme`）、共用投影欄位（`DrummerConcertProgress`）及 `project.pbxproj` 預登錄新檔；再以 5 個獨立 Git worktree 依 `model_select_dispatch` 路由委派 Codex 平行實作 `B～F`，禁止跨包修改同一份檔案。

| Slice | 負責內容 | 風險 | 獨占可寫入檔案 | 嚴格禁止 |
| --- | --- | --- | --- | --- |
| `DRUM-04A` | Build 18 凍結、共用設計 tokens、投影介面、`project.pbxproj` 預登錄、契約與 PLAN | L1 | `BeatLabStyle.swift`、`DrummerConcertProgress.swift`、`project.pbxproj`、預建 stub、`docs/slices/DRUM-04.md`、`PLAN.md` | 不改音訊核心／正式十關 |
| `DRUM-04B` | 全螢幕夜間舞台 UI Shell、HUD、示範提示、暫停面板 | L1 | `BeatLab/Views/DrummerStageView.swift`、`BeatLab/Views/PracticeComparisonView.swift` | 不改 `DrummerRhythmScene`、`PracticeView`、`PracticeStore`、音訊 |
| `DRUM-04C` | SpriteKit 恐龍／鼓面比例、音符可讀性、聚光燈／命中演出、森林朋友進度呈現 | L1 | `BeatLab/Views/DrummerRhythmScene.swift`、`BeatLab/Views/DrummerRig.swift`、`BeatLabTests/DrummerRigTests.swift`、`BeatLabTests/DrummerStagePolishTests.swift` | 不改 75% 加入門檻、`DrummerStageView`、音訊／判分 |
| `DRUM-04D` | 離線合成 3 首原創 60 BPM 4/4 無縫循環伴奏候選（森林木琴樂團／恐龍遊行／星空音樂會）、分軌 WAV 與授權紀錄 | L0 | `art-source/DRUM-04-music/**` | 不改任何 Swift／Xcode 檔案、不呼叫付費 API |
| `DRUM-04E` | 重用 `BLDSPSetPracticeBed` 實作「森林木琴樂團」4 小節伴奏與 1 小節示範伴奏、完整生命週期（暫停／續播／重試／退出／中斷／音量） | **L2** | `BeatLab/Audio/DrummerBackingTrack.swift`、`BeatLab/Audio/MetronomeAudio.swift`、`BeatLab/App/PracticeStore.swift`、`BeatLabTests/DrummerAccompanimentTests.swift` | 不改 `Sources/BeatLabDSP`、`Sources/BeatLabCore`、不另起時計或 UI Timer、不改 32 targets／判分 |
| `DRUM-04F` | 鼓手試玩準備／等待／結算／森林朋友慶祝／再挑戰與返回之夜間舞台風格統一 | L1 | `BeatLab/Views/PracticeView.swift`、`BeatLab/Views/GameResultView.swift` | 不改正式十關淺色體驗與保存規則、不改 `PracticeComparisonView`／`DrummerStageView` |
| `DRUM-04G` | 整合 B～F、跨包審查、Core／App／UI 完整回歸、Release 候選封存與內部 TestFlight 上傳 | **L2** | Orchestrator 整合分支與 `TestResults/DRUM-04-TF/**` | 不隱藏失敗測試、不跳過 Release 驗證 |
| `DRUM-04H` | Owner 與孩子在實體 iPhone 比較 Build 18 vs Build 19（GX-05 Experience Gate） | 驗收 | 人類實機試玩 | 不以 AI 自評或測試通過替代 |

## 共用契約（唯讀，由 DRUM-04A 固定）

- **色彩與按鈕 tokens**：`ConcertStageTheme`（`skyTop`、`skyBottom`、`surface`、`surfaceElevated`、`border`、`ink`、`muted`、`leftHand`、`rightHand`、`gold`、`goldInk`、`drumSkin`、`shadowInk`、`backgroundGradient`）與 `ConcertPrimaryButtonStyle`、`ConcertSecondaryButtonStyle`。
- **森林朋友即時進度投影**：`DrummerConcertProgress` 維持既有每小節 75% 命中門檻不變，提供唯讀欄位 `joinedBars`、`currentBarIndex`、`currentBarAccepted`、`currentBarRequired`、`currentBarRemaining`、`nextFriendName`、`friendsJoined`、`lastJoinedBar`、`energy`。
- **Accessibility IDs（不可破壞既有 UI 測試）**：
  - `activeLessonNumber`、`pausePractice`、`stopPractice`、`drummer.demo.replay`、`drummer.demo.skip`、`drummer.friends`、`jumpMatches`、`jumpCue`、`drummerPlayfield`、`rhythmGameStage`、`practiceTapPad.left`、`practiceTapPad.right`、`practicePaused`、`resumePractice`、`restartPractice`、`exitPausedPractice`、`practiceSummary`、`practiceStars`、`concertFriends`、`retryLesson`、`returnToJourney`、`comparison.eighth.drummer`。
- **音訊安全契約（L2）**：`DrummerBackingTrack.concertSamples(sampleRate:)` 回傳 16 秒（`rate * 16`）單聲道 `Float`，所有取樣皆有限且 `abs(sample) <= 0.19`（留足 headroom 供 click 與鼓聲混音且滿足 `BLDSPSetPracticeBed` 的 `<= 0.20` 上限）；首尾零交越淡入淡出無爆音；所有 PCM 於音訊 render callback 外預先合成。

## 驗證與回退

- **驗證**：`swift test`（Core 59/59）、`BeatLabTests` 完整套件（含新增 `DrummerAccompanimentTests`、`DrummerStagePolishTests`、更新後 `DrummerRigTests`）、`BeatLabUITests` 鼓手 3 項與既有失敗對照、Release `BeatLab.xcarchive`（Build 19）＋ `Assets.car`／離線音訊峰值／無爆音檢查＋內部 TestFlight「本人試玩」分發驗證。
- **回退**：各包獨立 branch／commit，整合前可獨立捨棄單一工作包；Build 18（`b486d2c` 與 TestFlight `0.1.0 (18)`）全程保留可隨時回退與對照。

Status：IN_PROGRESS（DRUM-04A 基準凍結完成，進入 B～F 平行實作）
