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

## 結果（2026-12-09）

**實作**
- C1～C5 由 Codex（gpt-6.1-terra，medium 推理強度，由 model_select_dispatch 指定為 T2）在各自的 worktree 中平行實作。Codex 的 sandbox 擋掉了 xcodebuild 和模擬器，所以 Codex 那邊沒有任何編譯或測試證據。
- 我把五個 patch 合併時沒有衝突，第一次就編譯成功；之後所有驗證都在整合分支上進行。

**整合時的修正**
- **C5 原本的修法無效**：它把暫停面板 overlay 移到外層容器，但「繼續」按鈕還是點不到。從失敗截圖看，面板畫在最上層，但點擊仍被下方的 UIKit 敲擊區和 SpriteKit 舞台攔走。改成暫停時讓遊戲區 `allowsHitTesting(false)`，同時把它設成 `accessibilityHidden`，修好了 DRUM-01 之前就存在的「最大字級時繼續按鈕點不到」問題。
- **「再挑戰一次」**：鼓手關重試時會先播恐龍示範，可以跳過。UI 測試也配合加上跳過步驟。
- **提示文字重複**：示範時下方提示改成「先聽，等一下換你」，不再和舞台上的「聽恐龍打」重複。

**驗證**
- **Core 59/59 PASS；App 144/144 PASS**（含新增的示範音訊、示範流程、舞台演出、音樂會推算等測試）。
- **鼓手 UI 測試 3/3 PASS**：
  - 新增 `testDrummerDemoPlaysThenHandsOverToJudgedRun`：示範出現、示範中敲鼓不計分、示範自動結束後接正式挑戰（32 個 target）。
  - 最大字級的暫停、繼續、退出。
  - 真實觸控、暫停、重試、零輸入。
- **PracticeUITests 全套：27 個測試，9 個失敗、1 個略過。**
  - 其中 8 個在 DRUM-01（a4558ca）的原始碼上用同樣的方式跑也會失敗，屬於既有問題，例如「Requires explicit saved-first fixture」。
  - 另 1 個（runner comparison）單獨重跑通過，在 DRUM-01 也通過；判定是當時同時在跑 Core 測試、機器負載高造成的不穩定。
- **禁止修改的範圍確認沒動**：`git diff a4558ca` 裡沒有 Sources/、DSP、lessons.json、ProgressRepository 的變更。
- 模擬器截圖已逐張看過：示範時音符落到鼓上、右鼓亮起、「聽恐龍打」和四個拍點；示範結束後接上「先聽 N 拍」和正式挑戰。

**未驗證／已知弱點**
- **森林朋友的外觀**：只是簡單幾何圖形，在舞台邊緣看起來像暗色小圓點，孩子未必看得出是「朋友」。需要 owner 試玩判斷是否值得投入美術。
- **示範音訊在真機上的延遲和對拍**：模擬器測不出來。
- **「換你！」畫面**：模擬器截圖沒有剛好拍到這一刻，目前只有 scene 單元測試的證據。
- **GX-05**：兒童理解、重玩意願的前後比較還沒做。

Status：IMPLEMENTED_LOCAL；build 17 已簽章，但安裝到手機失敗（CoreDeviceError 4016），手機需要解鎖並連線
