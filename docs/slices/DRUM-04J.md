# DRUM-04J — 森林音樂會：動態樂器分軌、正確成員身分、光束收斂與結算高潮（J0–J7）

對應 GitHub Issue：[BeatLab Issue #6](https://github.com/Gavin0099/BeatLab/issues/6)

## J0 基準凍結與技術盤點（2026-12-09）

- **凍結基準**：本機與遠端 `product-alpha/drummer-stage` 皆位於 `fb69e4d57163dccebfea2eeceb3249e8b4e27f41`（Build 21，`0.1.0 (21)`，已分發至內部 TestFlight 群組「本人試玩」，`IN_BETA_TESTING`，Build ID `ccd89476-3b2c-4b06-a8a7-793d0a1e3258`）。
- **下一個未使用版本號**：`0.1.0 (22)`（Build 22；本輪僅做本機 Release 封存候選，**TestFlight 上傳另待 Owner 明確核准**，保留 Build 21 對照）。
- **兩項實證技術風險與解方**：
  1. **動態音軌切換（L2）**：已核對 `Sources/BeatLabDSP/BeatLabDSP.c:175–184`，`BLDSPSetPracticeBed` 於 `d->started` 後直接拒絕更新。
     - **零 DSP 核心修改解方（Architecture-Safe）**：保留 `Sources/BeatLabDSP/**` 與 `BLDSPSetPracticeBed` **100% 不動**；於 `MetronomeAudio.swift` 新增 `DrummerStemMixer`，直接在**同一條 `AVAudioSourceNode` render callback**（含 `start()` 與 `PracticeResumeBridge.render()`）於 `BLDSPRender(...)` 後讀取同一權威 `BLDSPReadClock` 游標（`renderStartFrame`）混入 1 軌基底＋4 軌固定增益樂器聲部。控制端與 render thread 採 `os_unfair_lock_trylock`（audio thread 永不阻塞、零配置、零 ObjC／Swift runtime 呼叫），於下一個安全音樂邊界（半拍 `0.5s`＝小節首拍精準對齊）以 25 ms 線性 fade-in 切入防爆音；合成失敗時自動退回原 `BLDSPSetPracticeBed` 或純 click＋鼓聲。
     - **因此 J2 不需要修改 DSP 核心（`Sources/BeatLabDSP/**` 維持 0 diff）**，不破壞既有 156/468 組 C DSP 長測與非鼓手課程。
  2. **夥伴身分 bug 重現確認**：已核對 `DrummerStageView.swift:92`（僅傳 `progress.friendsJoined` 計數）、`DrummerRhythmScene.swift:410`（以 `index < joined` 點亮）及 `PracticeView.swift:854`／`GameResultView.swift:91`（僅傳 `concertFriends: Int?`）。若漏第 0 小節（三角龍）而第 1 小節（翼龍）達標（`joinedBars == [1]`），舞台與結算皆會錯誤點亮三角龍而非翼龍。
     - **統一成員位元遮罩契約（`DrummerConcertProgress.joinedMask: UInt8`）**：
       - Bit 0 (`0x01`)：小節 0 → 三角龍（木琴）
       - Bit 1 (`0x02`)：小節 1 → 翼龍（沙鈴）
       - Bit 2 (`0x04`)：小節 2 → 甲龍（鈴鼓）
       - Bit 3 (`0x08`)：小節 3 → 長頸龍（烏克麗麗）
       - J1、J2、J3、J4、J5 全面共用 `joinedBars` / `joinedMask`，嚴格維持原有 75% 命中門檻與 `TimingSession.matchingWindow`。

## Slice 切分與檔案權責（嚴格不相交）

| Slice | 風險 | 依賴 | Allowed Files | Forbidden Files |
| --- | --- | --- | --- | --- |
| **J0** | L1 | — | `docs/slices/DRUM-04J.md`, `PLAN.md`, `BeatLab/App/DrummerConcertProgress.swift`（僅純 `joinedMask` 投影）, `BeatLabTests/DrummerStemMixTests.swift`, `BeatLab.xcodeproj/project.pbxproj` | `Sources/**`, `BeatLab/Audio/**`, `BeatLab/Views/**`, `ai-governance-framework/**` |
| **J1** | L1 | J0 | `BeatLab/Audio/DrummerBackingTrack.swift`, `BeatLabTests/DrummerStemMixTests.swift`, `art-source/DRUM-04-music/drum04j/**` | `Sources/**`, `MetronomeAudio.swift`, `PracticeStore.swift`, `BeatLab/Views/**` |
| **J3** | L1 | J0 | `BeatLab/Views/DrummerStageView.swift`, `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerConcertProgressTests.swift`, `BeatLabTests/DrummerStagePolishTests.swift`, `BeatLabTests/DrummerStageDemoTests.swift` | `Sources/**`, `BeatLab/Audio/**`, `PracticeStore.swift`, `GameResultView.swift`, PNG 素材 |
| **J2** | L2 | J0, J1 | `BeatLab/Audio/MetronomeAudio.swift`, `BeatLab/App/PracticeStore.swift`（僅 `joinedMask` 音訊橋接與結果尾奏生命週期）, `BeatLabTests/DrummerAccompanimentTests.swift` | `Sources/BeatLabCore/**`, `Sources/BeatLabDSP/**`, `DrummerBackingTrack.swift`, `BeatLab/Views/**`, 評分／存檔／`lessons.json` |
| **J4** | L1 | J3 | `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStagePolishTests.swift` | `Sources/**`, `BeatLab/Audio/**`, `PracticeStore.swift`, `DrummerStageView.swift`, PNG 素材 |
| **J5** | L1 | J2, J4 | `BeatLab/Views/GameResultView.swift`, `BeatLab/Views/PracticeView.swift`, `BeatLabTests/DrummerStagePolishTests.swift` | `Sources/**`, `BeatLab/Audio/**`, 正式九關規則／星星／存檔 |
| **J6** | L2 | J1–J5 | Orchestrator 整合、全套回歸、模擬器截圖檢查、本機 Release Build 22 封存與驗證紀錄 | 未授權之 TestFlight 上傳、PR／merge、改動保護核心 |
| **J7** | 體驗 | J6 | Owner 與兒童真機對照 Build 21 vs Build 22（GX-05） | 不得由自動測試或 AI 自評宣告好玩 |

## 失敗路徑與安全回退

- **J1 音訊合成失敗／無效 sampleRate**：回傳 `nil`，不崩潰；所有 16 種 mask 總峰值嚴格 `<= 0.19`（低於 DSP `0.20` 上限）。
- **J2 動態分軌降級**：非 60 BPM、非 4/4、非 Click、開啟 Gap／Ladder、或 stem 合成失敗時安全降級至原固定伴奏或純 click＋鼓聲；暫停／續播保持原 sample cursor 相位；重試歸零 `mask = 0`；退出／背景／中斷／route change 立即停止播放與結果尾奏。
- **J3/J4/J5 降級與回退**：任一 slice 皆為獨立原子 commit，可單獨 revert；若 J7 試玩判定動態伴奏干擾跟拍，可單鍵切回 Build 21 或關閉動態分軌。

## 嚴格禁止

- 不重新生成恐龍圖片、不消耗 Google Flow 點數、不開付費 API、維持關閉 AI credit overages。
- 不修改 `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、既有 75% 加入門檻、判定窗口、星星、存檔與其他九關。
- 不新增治理框架；未經 Owner 明確核准不執行 TestFlight 上傳、PR 或 merge。

## J6 整合回歸、目視檢查與本機 Build 22 封存證據（2026-12-09）

- **切片提交清單（`product-alpha/drummer-stage`，基準 `fb69e4d`）**：
  - `J0`：`5d1c336` — Build 21 基準凍結、`joinedMask` 契約與 `DRUM-04J` 切片規劃
  - `J3`：`e4951b3` — 舞台改用真實 `joinedMask` 成員身分＋Perfect／Early／Late／Extra 與 4+ 連擊回饋
  - `J1`：`5542c11` — 原創 60 BPM 基底＋4 固定增益樂器聲部＋2 秒尾奏＋8 份 48kHz 離線試聽 WAV 與 SHA-256 `manifest.json`（`art-source/DRUM-04-music/drum04j/`）
  - `J4`：`5f89e4c` — 舞台聚光燈（`concert.beam.*`、`friend.beam`）與 4/4 光暈裁限於 `topY` 演出區上方，軌道零光束穿透
  - `J2`：`5536820` — L2 wait-free `DrummerStemMixer`（同一 `AVAudioSourceNode`＋`BLDSPReadClock` 游標、4 個直接 raw pointer 零 array indirection、0.5s 音樂邊界＋25ms 線性淡入、暫停續播保相位＋2 秒可跳過結果尾奏）
  - `J5`：`73e7aaa` — 結算頁改用真實 `concertJoinedBars: Set<Int>` 成員身分（跳小節精準點亮對應恐龍、4/4 全員大合奏標題與金框）且點任一按鈕／離開即刻停止尾奏（零延遲）
- **保護邊界稽核（`fb69e4d..HEAD`）**：
  - `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`ai-governance-framework/**`、`AGENTS.base.md`、正式九關規則／星星／存檔：**0 diff**。
- **工程回歸（全數一次通過，原始紀錄保存於 `TestResults/DRUM-04J-TF/`）**：
  - `BeatLabCore`（`swift test`）：**59 / 59 PASS**（0 failures，見 `TestResults/DRUM-04J-TF/core-tests.log`）
  - 全套無負載 `BeatLabTests`：**188 / 188 PASS**（0 failures，見 `TestResults/DRUM-04J-TF/full-app-tests.log`、`full-app.xcresult`）
  - 鼓手 UI 測試（`PracticeUITests`）：**3 / 3 PASS**（`testDrummerActualInputPauseRetryAndIsolatedZeroResult`、`testDrummerDemoPlaysThenHandsOverToJudgedRun`、`testDrummerMaximumTextControlsAndNoWriteOnExit`，見 `drummer-ui-tests.log`、`drummer-ui.xcresult`）
  - 實機模擬器截圖目視檢查（iPhone 17，`TestResults/DRUM-04J-TF/ui-shots/`）：確認演出聚光燈完全收斂於音符軌道上方、雙軌清晰無遮擋、五恐龍構圖完整、`0/4` 結算頁無假成功回饋、最大字級可讀可操作。
- **TestFlight 內部試玩交付（經 Owner 明確授權）**：
  - 封存路徑：`TestResults/DRUM-04J-TF/BeatLab.xcarchive`（`0.1.0 (22)`，`com.gavin0099.beatlab`，Team `P358EB3X9H`）。
  - **Build ID**：`7fd37e37-ec3e-41fb-94fa-807e27eb71be`
  - **App Store Connect 狀態**：`processingState = VALID`、`usesNonExemptEncryption = false`、`internalBuildState = IN_BETA_TESTING`、`externalBuildState = NOT_APPLICABLE`、繁體中文測試說明已儲存。
  - **內部測試群組**：`本人試玩`（`f22292e2-82b7-4d27-a534-820bb2cef5d1`），群組保留版本 `["9", "10", "11", "12", "13", "18", "19", "20", "21", "22"]`（**Build 21 `ccd89476-3b2c-4b06-a8a7-793d0a1e3258` 完整保留作為對照基準**；詳見 `TestResults/DRUM-04J-TF/asc-testflight-distribution.json`）。
  - **J7 真機與兒童 A/B 盲測試玩清單**：[DRUM-04J-J7-playtest-checklist.md](DRUM-04J-J7-playtest-checklist.md)。
- **尚未宣告完成（Not Claimed / Pending）**：
  - `J7` 真機試玩（Build 21 vs Build 22）、真機喇叭混音動態／FPS 與兒童 GX-05 體驗驗收（**PENDING / NOT RUN**）
  - AI 美術素材商用授權確認（未完成）
  - 工程測試通過不等於遊戲體驗驗收通過；本輪暫停新增功能、美術改版與治理擴充，待 `J7` 實測回饋再決策。

Status：TESTFLIGHT_OWNER_TRIAL_AVAILABLE（J0–J6 完成且 Build 22 已於 TestFlight「本人試玩」進入 IN_BETA_TESTING，保留 Build 21 對照；J7 真機與兒童體驗驗收 PENDING）
