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

Status：IN_PROGRESS（啟動 K1 與 K2 平行實作）
