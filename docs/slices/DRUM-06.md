# DRUM-06 — 視覺層級、打擊爽感、五階段舞台演出與真機伴奏可聽度修正

- **授權基準**：`product-alpha/drummer-stage` HEAD `b7f93d9`（Build 25 `0.1.0 (25)`，`506593a4-f23a-4b24-b489-4013b378daee`，TestFlight「本人試玩」`IN_BETA_TESTING`）。
- **風險等級**：**L2**（因包含 `DRUM-06-AUDIO` 修正 `BeatLab/Audio/DrummerBackingTrack.swift` 離線樣本頻段與可聽度；**零修改** `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/MetronomeAudio.swift`、`BeatLab/App/PracticeStore.swift`、`lessons.json`、75% 加入門檻、判分／星星／存檔、其餘九關、既有恐龍與背景 PNG 素材、治理框架）。

## 真機「打鼓時沒聽到音樂」根因證據（實測原始碼稽核）

核對 `BeatLab/Audio/DrummerBackingTrack.swift`（lines 61–93）與 `Sources/BeatLabDSP/BeatLabDSP.c`（line 165）確認：
1. **0/4 基礎軌道位於手機喇叭無法發聲的低頻且音量極低**：`base` 為 `87.31–130.81 Hz` 純弦波、振幅僅 `0.025`（`-32 dBFS` 峰值／`-35 dBFS` RMS），乘上預設 `volume = 0.7` 後在 iPhone 喇叭低頻滾降下實際聽感近乎靜音（較 `0.70` 節拍 click 與 `0.35` 鼓聲低約 `30+ dB`）。
2. **四條夥伴分軌 RMS 僅 `0.005–0.008`（`-42 ~ -46 dBFS`）**：即使夥伴加入，木琴／沙鈴／鈴鼓／烏克麗麗在手機外放時仍被 `0.70` click 與 `0.35` 鼓聲完全掩蓋。
3. **不破壞安全邊界之修正**：僅更新 `BeatLab/Audio/DrummerBackingTrack.swift` 離線合成內容，將 `base` 改為 `220–660 Hz` 溫暖中頻木琴和弦＋八度低音脈動（RMS `>= 0.030`），並提升四條夥伴分軌的中頻泛音與清晰度（各分軌 RMS `>= 0.018`，全員合奏 RMS `>= 0.055`），同時**嚴格維持全部 16 組遮罩（`0b0000..0b1111`）線性疊加且峰值 `<= maxPeak (0.19)`**，零削峰、零改動 `MetronomeAudio.swift` 與 `Sources/BeatLabDSP/`。

## 平行工作包切分（嚴格檔案隔離）

| Batch | Slice | 目標 | 執行方式 | Allowed Files |
| --- | --- | --- | --- | --- |
| **1** | **DRUM-06-AUDIO** | 修正 iPhone 外放聽不到伴奏（中頻基礎和弦脈動＋4 樂器清晰分軌，全 16 組 mask 嚴格 `<= 0.19` 峰值、零削峰） | Codex (`wt-06audio`) | `BeatLab/Audio/DrummerBackingTrack.swift`, `BeatLabTests/DrummerStemMixTests.swift` |
| **1** | **DRUM-06A** | HUD 精簡為 2 層兒童視覺層級（~15%）、清楚任務句「再跟上 N 拍，{夥伴}就會加入！」、弱化技術資訊、移除遮擋軌道的浮動「接下一拍」膠囊（保留 VoiceOver／UI test identifiers 與 AX5 可用性） | Codex (`wt-06a`) | `BeatLab/Views/DrummerStageView.swift`, `BeatLabTests/DrummerConcertProgressTests.swift` |
| **1** | **DRUM-06C** | 解除 `rigHeight` 176pt 硬上限，將舞台擴展至 ~30%（`rigHeight` 隨手機高度增至 `<= 246pt`、主角與夥伴更大）、軌道收斂至 ~40%（保證全機型 `laneTopY - hitY >= 130pt`）、鼓組 ~15%、全動態邊界零裁切 | Codex (`wt-06c`) | `BeatLab/Views/DrummerStageLayout.swift` |
| **1** | **DRUM-06D-RIG** | 等待中夥伴非幽靈化（減輕暗色覆蓋、未加入也能隨拍輕輕搖擺與拍手律動，不揮樂器；Reduce Motion 靜止）＋ `DrummerStageBackdrop` 五階段舞台燈光／螢火蟲／串燈隨加入人數 0→4 漸進升溫 | Codex (`wt-06d`) | `BeatLab/Views/ForestBandMemberRig.swift`, `BeatLabTests/ForestBandMemberRigTests.swift`, `BeatLab/Views/DrummerStageBackdrop.swift` |
| **2** | **DRUM-06BE** | 移除右上 `1 & 2 &`；非幽靈探頭等待（`unjoinedFriendAlpha = 0.88`）＋躍上舞台聚光燈登場；高對比中文分級回饋（`完美！`／`很棒！`／`再試試`）＋ 12 顆星光粒子＋雙環金色震波＋強彈力鼓面壓縮；主角隨連擊更開心；五階段舞台燈光與連擊能量連動 | Codex (`wt-06be`) | `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStageEvolutionTests.swift`, `BeatLabTests/DrummerStagePolishTests.swift`, `BeatLabTests/PracticeStoreTests.swift` |
| **3** | **DRUM-06-INT** | 整合全數工作包、離線 WAV 頻譜與響度稽核（Before vs After）、Core + 全套無負載 App + 鼓手 UI 3/3 回歸、iPhone 17 模擬器多階段實景截圖目視檢查、受保護路徑 0 diff | Orchestrator | `docs/slices/DRUM-06.md`, `PLAN.md` |
| **4** | **DRUM-06F** | 真機試玩（確認聽得到音樂、打擊爽感、五階段氛圍）與兒童實際體驗驗收 | Owner & 孩子 | 體驗驗收，不得由自動測試代宣告 |

## 保護邊界與回退

- **0 diff 保護範圍**：`Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/MetronomeAudio.swift`、`BeatLab/App/PracticeStore.swift`、`BeatLab/Resources/**`、`BeatLab/Assets.xcassets/**`、`ai-governance-framework/**`、`AGENTS.base.md`。
- **回退**：每一工作包獨立提交；TestFlight 上 Build 21–25 完整保留對照。

## DRUM-06 整合回歸與視覺驗證結果（2026-12-10）

- **Batch 1 提交**：`a6a9128`（`DRUM-06-AUDIO`／`06A`／`06C`／`06D`，4 路平行 Codex worktree 零檔案衝突整合）
- **Batch 2 + 整合修正**：`DRUM-06BE`（`DrummerRhythmScene.swift`）＋整合修復 2 項初跑回歸（保留原始紀錄 `TestResults/DRUM-06-TF/full-app-tests-initial-203of205.log`：修正 SpriteKit `//band.rig.base` 從場景根節點誤找導致後排夾邊失效，改為逐成員路徑 `band.rig.\(index)/band.rig.group/band.rig.base`；並將 `DrummerRigTests` 改為讀取共用 `DrummerStageLayout`）。
- **保護邊界稽核（`b7f93d9..HEAD`）**：
  - `Sources/`、`BeatLab/Audio/MetronomeAudio.swift`、`BeatLab/App/`、`BeatLab/Resources/`、`BeatLab/Assets.xcassets/`、`ai-governance-framework/`、`AGENTS.base.md`：**0 diff**。
- **全套自動化測試（`TestResults/DRUM-06-TF/`）**：
  - `BeatLabCore`（`swift test`）：**59 / 59 PASS**
  - 全套無負載 `BeatLabTests`：**205 / 205 PASS**（0 failures，含 `testAudibleMidrangePresenceForIPhoneSpeakers`、`testDrum06FeedbackLabelsNonGhostWaitingAndFiveStageLighting`、`testAllBandMembersStayStrictlyInsideStageBoundsAcrossPeakEntranceAndBeatFrames`）
  - 鼓手 UI 測試（`PracticeUITests`）：**3 / 3 PASS**（含 Demo→Playing、實際點擊與 AX5 最大字級）
- **iPhone 17 模擬器實景截圖目視確認（`TestResults/DRUM-06-TF/ui-shots/`）**：
  - 頂部 HUD 精簡為兩層兒童視覺層級、無右上 `1 & 2 &`、無遮擋軌道的浮動「接下一拍」膠囊；舞台擴展至 ~30%（主角與 4 位夥伴明顯放大且零裁切）；未加入夥伴改為溫暖暮色探頭等待（非幽靈半透明）；Demo 與 Playing 畫面高度零跳動；AX5 最大字級全按鈕可操作。
- **TestFlight 內部試玩分發（經 Owner 2026-12-10 明確授權）**：
  - 封存路徑：`TestResults/DRUM-06-TF/BeatLab.xcarchive`（`ARCHIVE SUCCEEDED`、`com.gavin0099.beatlab`、`0.1.0 (26)`、來源 `1e73067`、`Assets.car` 27 組恐龍／樹屋／鼓面素材齊全）。
  - **Build ID**：`2cf807e6-7e46-4579-8e3b-264ea2b7dd48`
  - **App Store Connect 狀態**：`processingState = VALID`、`usesNonExemptEncryption = false`、`internalBuildState = IN_BETA_TESTING`、`externalBuildState = NOT_APPLICABLE`、繁體中文測試說明已儲存（收據：`TestResults/DRUM-06-TF/asc-testflight-distribution.json`）。
  - **內部群組 `本人試玩` 保留版本**：`["9", "10", "11", "12", "13", "18", "19", "20", "21", "22", "23", "24", "25", "26"]`（Build 21～25 完整保留對照）。
- **待真機驗收（NOT RUN）**：
  - `DRUM-06F`：iPhone 實體喇叭確認 Bar 1 基礎伴奏與 4 夥伴樂器分軌明顯可聽、打擊爽感、五階段舞台演出與兒童主動重玩意願。

Status：TESTFLIGHT_OWNER_TRIAL_AVAILABLE（DRUM-06 整合完成且 Build 26 已於 TestFlight「本人試玩」進入 IN_BETA_TESTING，保留 Build 21–25 對照；DRUM-06F 真機喇叭聽感與兒童體驗驗收 PENDING）
