# DRUM-04K — 森林音樂會：扇形不遮擋站位、舞台分層、恐龍收集目標與戲劇化登場回饋（K1–K2 → Build 23）

- **授權來源**：Owner 針對 Build 22 真機截圖檢討後明確授權執行 `DRUM-04K`，完成全套回歸與截圖核對後直接分發 **Build 23（`0.1.0 (23)`）** 至 TestFlight「本人試玩」群組（完整保留 Build 21 與 Build 22 供對照）。
- **基準**：`product-alpha/drummer-stage` HEAD `0840bf5`（Build 22 `7fd37e37-ec3e-41fb-94fa-807e27eb71be`，`IN_BETA_TESTING`）。
- **風險等級**：**L1**（純 UI／SpriteKit 呈現與 HUD 目標引導；**零更動**音訊引擎、DSP 核心、動態分軌混音、75% 門檻、判分、星星、存檔與正式九關）。

## 切片切分與嚴格檔案權責

| Slice | 內容 | Allowed Files | Forbidden Files |
| --- | --- | --- | --- |
| **K1** | HUD 改用 4 隻恐龍真實小頭像徽章＋「森林樂團 X/4」明確收集計數；釐清黃色條為「曲目進度」消除與「命中 X/32」混淆；保留大字級與所有既有 Accessibility ID | `BeatLab/Views/DrummerStageView.swift`, `BeatLabTests/DrummerConcertProgressTests.swift` | `Sources/**`, `BeatLab/Audio/**`, `BeatLab/App/**`, `DrummerRhythmScene.swift`, `GameResultView.swift`, `PracticeView.swift`, PNG 素材 |
| **K2** | 扇形不遮擋五恐龍站位（後排翼龍／長頸龍拉高外展開、臉與樂器完整露出）；移除左上角抽象空心燈（`lamp.0..3`）；新增舞台地板與金色邊界線（`stageFloorY = topY + 24`）使光束與軌道頂緣（`topY + 20`）零重疊；強化夥伴加入瞬間放大跳躍＋6 顆星光綻放（遵守 Reduce Motion） | `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStagePolishTests.swift` | `Sources/**`, `BeatLab/Audio/**`, `BeatLab/App/**`, `DrummerStageView.swift`, `GameResultView.swift`, `PracticeView.swift`, PNG 素材 |
| **K3 (整合與 Build 23)** | 合併 K1＋K2、保護邊界 0 diff 稽核、Core + 全套無負載 App + 3 項鼓手 UI 回歸、iPhone 17 模擬器截圖目視檢查、封存並上傳 Release Build 23 至 TestFlight「本人試玩」（保留 Build 21/22）、同步 GitHub Issue #5／#6 | Orchestrator 整合與文件同步 | 未授權之外部測試／App Store 送審／PR／merge／修改保護核心 |

## 失敗路徑與安全回退

- 恐龍頭像 `UIImage(named:)` 缺失時安全退回既有 SF Symbol 圓章，不崩潰。
- `Reduce Motion` 開啟時，夥伴加入跳躍、縮放彈跳與星光綻放維持靜態清晰顯示、零殘影。
- K1 與 K2 為獨立原子 commit，任一項若真機試玩不理想可單獨 revert 或直接切回 TestFlight Build 21／Build 22。

## 整合驗證與 Build 23 TestFlight 交付證據（2026-12-10）

- **切片提交（`product-alpha/drummer-stage`，基準 `0840bf5`）**：
  - `K0`：`a1596a5` — `DRUM-04K` 切片契約與 `PLAN.md` 同步
  - `K1`：`041c84c` — HUD 四恐龍小頭像徽章＋「森林樂團 X/4」計數＋「曲目進度」明確標示（`BeatLab/Views/DrummerStageView.swift`、`BeatLabTests/DrummerConcertProgressTests.swift`）
  - `K2`：`b097bc4` — 扇形不遮擋五恐龍站位、移除左上角冗餘圓燈（`lamp.0..3`）、新增舞台地板與金色邊界線（`stageFloorY = topY + 24`）零軌道光束重疊、夥伴加入放大跳躍＋6 顆星光綻放（`BeatLab/Views/DrummerRhythmScene.swift`、`BeatLabTests/DrummerStagePolishTests.swift`）
- **保護邊界稽核（`0840bf5..HEAD`）**：
  - `Sources/`、`BeatLab/Audio/`、`BeatLab/App/`、`ai-governance-framework/`、`AGENTS.base.md`、正式九關規則／判分／存檔：**0 diff**。
- **全套工程回歸（原始紀錄保存於 `TestResults/DRUM-04K-TF/`）**：
  - `BeatLabCore`（`swift test`）：**59 / 59 PASS**（0 failures）
  - 全套無負載 `BeatLabTests`：**190 / 190 PASS**（0 failures，見 `TestResults/DRUM-04K-TF/full-app-tests.log`）
  - 鼓手 UI 測試（`PracticeUITests`）：**3 / 3 PASS**（見 `drummer-ui-tests.log`）
  - iPhone 17 模擬器實景截圖目視檢查（`TestResults/DRUM-04K-TF/ui-shots/`）：確認五恐龍臉與樂器無遮擋、舞台地板金色邊界線與音符軌道零重疊、HUD 四恐龍小頭像＋「森林樂團 X/4」＋「曲目進度」清晰無截斷（含最大字級）。
- **TestFlight 內部分發（經 Owner 授權）**：
  - 版本：`com.gavin0099.beatlab` · `0.1.0 (23)` · Build ID `8fea72af-f068-4408-b137-6784697033e6`
  - 狀態：`processingState = VALID`、`usesNonExemptEncryption = false`、`internalBuildState = IN_BETA_TESTING`、`externalBuildState = NOT_APPLICABLE`、繁體中文測試說明已儲存（收據：`TestResults/DRUM-04K-TF/asc-testflight-distribution.json`）
  - 內部群組 `本人試玩` 保留版本：`["9", "10", "11", "12", "13", "18", "19", "20", "21", "22", "23"]`（**Build 21 與 Build 22 皆完整保留對照**）。
- **尚未宣告完成（Not Claimed / Pending）**：
  - 真機試玩（Build 21 vs Build 22 vs Build 23）、真機喇叭混音動態／FPS 與兒童 GX-05 體驗驗收（**PENDING**）
  - AI 美術素材商用授權確認（**PENDING**）

Status：TESTFLIGHT_OWNER_TRIAL_AVAILABLE（Build 23 已進入 TestFlight「本人試玩」IN_BETA_TESTING，保留 Build 21／22 對照；真機與兒童體驗驗收 PENDING，暫停新增開發）
