# DRUM-02 — 恐龍鼓手核心循環：先聽恐龍、換你打、森林音樂會

## 決策

Owner 2026-12-09 指示「都做：不只要準確，也要有誘因讓小孩練習」，因此 A、B、C 三個方向都納入（分析見 `docs/design/GX-04-core-loop-analysis.md`）。
- **A 學習**：恐龍先打一小節示範，不計分；畫面出現「換你！」之後，接著跑原本的計分挑戰。
- **B 回饋**：打中越多，舞台越亮；漏拍時稍微變暗，音樂不停。
- **C 誘因**：「森林音樂會」。每完成一小節，就有一位森林朋友加入樂團，四小節共四位。結算時顯示今天加入了幾位。

C 先只做一個情境，用來驗證誘因，不是每關各做一套美術。GX-03（真人試玩基準，用 build 16）和這份實作同時進行。

## 不能動的地方

不改 `Sources/BeatLabCore`、RenderKernel／DSP、TimingSession、匹配窗口、校準、星星規則、存檔與解鎖、其他九關、第三關的譜。
正式挑戰仍是 32 個 target，約 20.18 秒，判定方式和 build 16 完全相同。
示範階段：沒有 TimingSession、不計分、不保存；敲鼓只發出聲音，不算 extra。
森林朋友是從實際判定結果推算出來的畫面，不是新的貨幣，也不會存檔。

## 介面（stub commit 固定）

- `BeatLab/Audio/DrummerDemoAudio.swift`：`DrummerDemoTiming`、`MetronomeAudio.playDrummerDemo(steps:stepsPerBeat:bpm:)`、`stopDrummerDemo()`
- `BeatLab/App/DrummerConcertProgress.swift`：`DrummerConcertProgress(snapshot:elapsed:)` → `friendsJoined`、`lastJoinedBar`、`energy`
- `PracticeStore`：`Phase.demo`、`demo`、`demoElapsed`、`startDrummerDemo`、`replayDrummerDemo`、`skipDrummerDemo`
- `GameResultView.concertFriends: Int?`

## 平行工作包（Codex，每個包在自己的 worktree，彼此不改同一個檔案）

| 包 | 檔案 |
| --- | --- |
| C1 示範音訊 | `BeatLab/Audio/DrummerDemoAudio.swift`、`BeatLab/Audio/MetronomeAudio.swift`、`BeatLabTests/MetronomeAudioTests.swift` |
| C2 示範流程 | `BeatLab/App/PracticeStore.swift`、`BeatLabTests/PracticeStoreTests.swift` |
| C3 舞台演出 | `BeatLab/Views/DrummerRhythmScene.swift`、`BeatLab/Views/DrummerStageView.swift` |
| C4 音樂會推算與結算 | `BeatLab/App/DrummerConcertProgress.swift`、`BeatLab/Views/GameResultView.swift`、新增 `BeatLabTests/DrummerConcertProgressTests.swift` |
| C5 最大字級「繼續」按鈕 | `BeatLab/Views/PracticeComparisonView.swift`、`BeatLabUITests/PracticeUITests.swift` |
| 整合（Claude） | 合併、pbxproj、完整測試、真機 build 17、本文件 |

## 驗收

- 工程：Core、App、UI 測試全部通過；確認不能動的檔案沒有變動。
- 產品：只能用 GX-05 判斷。由同一個孩子、在同一支手機上，比較 build 16 和 build 17。自動化測試、截圖、AI 自評都不能拿來宣告「好玩」。

Status：IN_PROGRESS（2026-12-09）
