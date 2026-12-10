# DRUM-04L — 100 倍遊戲體驗進化計畫（L0–L9 → Build 24 Product Quality Candidate）

- **授權基準**：`product-alpha/drummer-stage` HEAD `69746d7`（Build 23 `0.1.0 (23)`，`8fea72af-f068-4408-b137-6784697033e6`，TestFlight「本人試玩」`IN_BETA_TESTING`；Build 21／22／23 皆保留對照）。
- **核心產品定位**：孩子不是在做打鼓練習，而是在透過打鼓把一場只有一隻恐龍的音樂會，逐步變成完整的森林樂團；舞台是獎勵，節奏操作是核心。
- **風險等級**：**L1**（純 View / SpriteKit 呈現、生命週期容器穩定化與響應式版面契約；**零修改** `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、`BeatLab/App/PracticeStore.swift`、`lessons.json`、75% 加入門檻、判分／星星／存檔、其他九關與現有恐龍 PNG 素材）。

---

## L0 根因重現紀錄（Build 23 `69746d7` 實測證據）

透過量測 Build 23 iPhone 17 實景截圖（`1206×2622 px @3x` = `402×874 pt`）與核對原始碼，已確認造成開始遊戲畫面跳動、閃爍與排版不穩的 **5 項實證根因**：

1. **實測 50.0 pt 垂直跳動與全場景重建（P0 — 確認根因）**：
   - 截圖實測：`drum04k_demo_build23.png`（`.demo`）之舞台頂緣 `245.3 pt`、金色舞台線 `414.0 pt` → `drum04k_judged_build23.png`（`.playing`）瞬間跳至舞台頂緣 `195.3 pt`、金色舞台線 `363.7 pt`（**垂直位移 −50.0 pt**）。
   - 根因：`DrummerHUD`（`DrummerStageView.swift:129-134`）僅在 `practice.phase == .demo` 插入 44pt 高的 `demoButtons`（`再聽一次`／`跳過`）＋6pt 間距；示範結束切換至正式演奏時該列消失，導致 `SpriteView` 高度驟增 50pt，觸發 `DrummerRhythmScene.update()` 中 `builtSize != size → rebuild() → removeAllChildren()` 全場景摧毀重建與閃爍。
2. **啟動初期容器切換閃爍（P0 — 確認根因）**：
   - `PracticeView.swift:32` 僅在 `.demo/.playing/.paused` 或 `(.preparing && isResuming)` 顯示 `PracticeComparisonView`；初始 `.preparing`（`isResuming == false`）落入 `else` 分支之 `ScrollView` 轉圈卡片，隨即又銷毀 `ScrollView` 改掛 `PracticeComparisonView`，造成首頁→準備→示範兩次容器切換與 `DrummerRhythmScene` 二次 `rebuild()`。
3. **HUD `ViewThatFits` 文字長度改變導致局中高度跳動（P0 — 確認根因）**：
   - `DrummerHUD`（`DrummerStageView.swift:142-154`）使用橫向 `ViewThatFits` 包覆動態長度的提示文案（例如「跟著節拍，邀請森林朋友」vs「再跟上 6 拍，邀請長頸龍」），在窄螢幕（如 iPhone SE 375pt）或文字切換時會於曲目進行中翻轉單行／雙行高度，再度觸發 `DrummerRhythmScene.rebuild()` 並重置 `previousJoinedMask`、導致已加入恐龍重複播登場動畫。
4. **開始預備倒數硬編碼 4.0 秒（P1 — 確認根因）**：
   - `DrummerStageView.swift:18` 寫死 `practice.elapsed < 4`，未由 `lesson.bpm` 推導通用 4 拍時間（`4 * 60 / Double(lesson.bpm)`）。
5. **鼓面視覺與 SwiftUI 觸控區各自硬編碼（P1 — 確認根因）**：
   - `DrummerStageView.swift:59` 寫死 `TapPad` 高度 `110pt`，而 `DrummerRhythmScene.swift:74` 各自寫死 `hitY = 66`、鼓身 `14...66`，缺乏單一共用版面計算契約。

**受保護核心確認**：上述 5 項根因**全數位於 `BeatLab/Views/`**，無需改動 `PracticeStore.swift`、`MetronomeAudio.swift`、`Sources/BeatLabDSP/` 或 `Sources/BeatLabCore/`。

---

## Slice 切分與批次執行策略（嚴格檔案隔離）

| Batch | Slice | 目標 | 執行方式 | Allowed Files |
| --- | --- | --- | --- | --- |
| **A** | **L0** | Build 23 根因重現、契約與 `PLAN.md` 凍結 | Orchestrator | `docs/slices/DRUM-04L.md`, `PLAN.md` |
| **A** | **L1** | 固定遊戲容器（涵蓋 `.preparing`）、Demo 按鈕移入固定 Overlay（零 50pt 跳動）、鎖定 HUD 高度不因文案翻行、通用 4 拍倒數、Scene resize 不重播已加入動畫、重玩／暫停清乾淨殘留特效 | Codex (`wt-l1`) | `BeatLab/Views/PracticeView.swift`, `BeatLab/Views/PracticeComparisonView.swift`, `BeatLab/Views/DrummerStageView.swift`, `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStagePolishTests.swift` |
| **B** | **L2** | 建立純函式共用響應式版面契約 `DrummerStageLayout.swift`（統一鼓面位置、SwiftUI `TapPad` 高度、音符預讀軌道、舞台高度、扇形站位、外部判定區與提示區），接入 `DrummerStageView` 與 `DrummerRhythmScene` | Codex (`wt-l2`) + Orchestrator 登錄 `pbxproj` | `BeatLab/Views/DrummerStageLayout.swift`, `BeatLab/Views/DrummerStageView.swift`, `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStageEvolutionTests.swift` |
| **C** | **L3** | HUD 資訊減法：移除重複恐龍頭像（由舞台承擔成員身分）、以「森林樂團 X/4」為主目標、精簡進度條、降低命中數與 BPM 權重 | Codex (`wt-l3`，與 L4/L7 平行) | `BeatLab/Views/DrummerStageView.swift`, `BeatLabTests/DrummerConcertProgressTests.swift` |
| **C** | **L4** | 森林音樂會沉浸世界：建立 `DrummerStageBackdrop.swift`（夜晚森林松林層次、暖色串燈、柔和螢火蟲、統一木質／發光舞台地板與五恐龍共用腳底接觸陰影、4/4 全員慶典光效） | Codex (`wt-l4`，與 L3/L7 平行) | `BeatLab/Views/DrummerStageBackdrop.swift`, `BeatLabTests/DrummerStageEvolutionTests.swift` |
| **C** | **L7** | 音樂會高潮與結算體驗：以「完成一場森林音樂會！」為主情緒、誠實呈現星星與真實 `concertJoinedBars` 成員、成績數據降為次要卡、無延遲重玩／返回並立即中斷尾奏 | Codex (`wt-l7`，與 L3/L4 平行) | `BeatLab/Views/GameResultView.swift`, `BeatLab/Views/PracticeView.swift`, `BeatLabTests/DrummerStagePolishTests.swift` |
| **D** | **L5** | 打擊手感 2.0 ＋ 接上 `DrummerStageBackdrop`：音符接近鼓面預亮、按下立即回饋、單次乾淨金色 Perfect 震波、Early／Late 移至音符通行區外側、柔和連擊舞台張力 | Codex (`wt-l5`，循序) | `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLabTests/DrummerStagePolishTests.swift` |
| **D** | **L6** | 首次遊玩、倒數與連續漏拍引導：整合既有 Demo（「先聽恐龍打」）→ Count-in（「準備好了嗎？」→「換你了！」）→ 連漏時降噪溫和引導（「沒關係，接下一拍」），不增加等待時間或改節奏 | Codex (`wt-l6`，循序) | `BeatLab/Views/DrummerRhythmScene.swift`, `BeatLab/Views/DrummerStageView.swift`, `BeatLabTests/DrummerStageEvolutionTests.swift` |
| **E** | **L8** | 全套整合回歸（含連續 20 次開始／重開穩定性、`<= 1pt` 階段切換不跳動、鼓面＝觸控區驗證、Core + 全套無負載 App + 3 項鼓手 UI + 多尺寸實景截圖目視檢查、保護路徑 0 diff）與本機 Release Build 24 封存 | Orchestrator | 文件與驗證證據（**TestFlight 上傳待 Owner 授權**） |
| **F** | **L9** | Build 24 真機（含 60 FPS／frame-time 量測）與兒童 GX-05 體驗驗收（對照 Build 23） | Owner & 孩子 | 體驗驗收，不得由自動測試代宣告 |

## 保護邊界與回退

- **0 diff 保護範圍**：`Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、`BeatLab/App/PracticeStore.swift`、`lessons.json`、`ai-governance-framework/**`、`AGENTS.base.md`、所有恐龍 PNG 素材。
- **回退**：每一 Slice 皆為獨立原子 commit；若任一階段異常可單獨 revert，且 TestFlight 上 Build 21／22／23 持續保留。

## L8 整合回歸、Engineering Gate 與本機 Build 24 候選證據（2026-12-10）

- **切片提交清單（`product-alpha/drummer-stage`，基準 Build 23 `69746d7`）**：
  - `L0`：`d9235f0` — Build 23 `50.0 pt` 跳動根因重現紀錄、契約與新檔登錄
  - `L1`：`d5f457e` — 單一穩定容器（含 `.preparing`）、Demo 按鈕移入不位移 Overlay、HUD 固定行數、BPM 通用 4 拍倒數、Scene sub-point 防抖＋保留已加入狀態＋連續 20 次重開零殘留
  - `L2`：`01f9adb` — 共用響應式版面契約 `DrummerStageLayout.swift`（SwiftUI `TapPad` 與 SpriteKit 鼓面同源驗證）
  - `L3`：`8852fc7` — HUD 資訊減法（移除重複頭像、以「森林樂團 X/4」為主目標、精簡曲目進度與技術資訊）
  - `L4`：`1f26f13` — 森林音樂會沉浸世界 `DrummerStageBackdrop.swift`（松林景深、暖色串燈、微弱螢火蟲、統一木質舞台地板與五恐龍共用接觸陰影）
  - `L7`：`96d6ce8` — 結算頁以「完成一場森林音樂會」為主情緒、誠實呈現星星與真實成員＋樂器角色、成績數據降為次要卡
  - `L5`：`0e63f0a` — 接入 `DrummerStageBackdrop` ＋ 打擊手感 2.0（音符接近預亮、按下形變回彈、單次乾淨金色 Perfect 震波、判定文字移出音符通行軌道）
  - `L6`：`38181ce` — 首次遊玩倒數引導（「準備好了嗎？」→「換你了！」＋4 拍點）與連續漏拍溫和降噪（「沒關係，接下一拍」）
  - `L8 fix`：`483178f` — 初跑全套 App 發現 1 項回歸（196/197，`DrummerStageEffectTests` 斷言剛命中連擊 `alpha > 0.9`），保留原始失敗紀錄 `full-app-tests-initial-196of197.log`，修正 `comboNumber.alpha` 為 `1.0` 起跳後快速淡出並重跑全綠
- **保護邊界稽核（`69746d7..HEAD`）**：
  - `Sources/`、`BeatLab/Audio/`、`BeatLab/App/`、`ai-governance-framework/`、`AGENTS.base.md`、`BeatLab/Resources/`、`BeatLab/Assets.xcassets/`：**0 diff**。
- **全套自動化測試與實測證據（`TestResults/DRUM-04L-TF/`）**：
  - `BeatLabCore`（`swift test`）：**59 / 59 PASS**（`core-tests.log`）
  - 全套無負載 `BeatLabTests`：**197 / 197 PASS**（0 failures，`full-app-tests.log`；初跑 196/197 原始紀錄保留於 `full-app-tests-initial-196of197.log`）
  - 鼓手 UI 測試（`PracticeUITests`）：**3 / 3 PASS**（`drummer-ui-tests.log`）
  - **實景像素位移驗證（iPhone 17 `1206×2622 @3x`）**：Demo 聆聽 `328.67 pt` → Demo 換你 `328.67 pt` → Count-in `328.67 pt` → Playing `328.67 pt`，**最大位移 `0 px / 0.00 pt`**（遠優於 `<= 1 pt` 門檻，徹底消除 Build 23 之 `−50.00 pt` 跳動）。
- **Engineering Gate（10/11 本機通過，1/11 真機待測）**：
  - 首次進入不閃爍／不錯位（PASS）、連續 20 次開始／重開無殘留（PASS）、階段切換位移 `0.00 pt <= 1 pt`（PASS）、視覺鼓面 100% 落於 SwiftUI 觸控區內（PASS）、既有音訊時間軸不變（PASS）、夥伴與判定字不遮擋音符軌道（PASS）、小／大螢幕與最大字級無裁切（PASS）、Reduce Motion 驗證（PASS）、Core/App/UI 全綠（PASS）、保護路徑 0 diff（PASS）；**真機 60 FPS 與 frame-time 量測（PENDING `L9`）**。
- **TestFlight 內部試玩分發（經 Owner 授權）**：
  - 封存路徑：`TestResults/DRUM-04L-TF/BeatLab.xcarchive`（`ARCHIVE SUCCEEDED`、`com.gavin0099.beatlab`、`0.1.0 (24)`、`Assets.car` 18/18 恐龍與樂團素材齊全）。
  - **Build ID**：`a2945dea-ec38-4ed4-bd1e-f7c15d1ded9c`
  - **App Store Connect 狀態**：`processingState = VALID`、`usesNonExemptEncryption = false`、`internalBuildState = IN_BETA_TESTING`、`externalBuildState = NOT_APPLICABLE`、繁體中文測試說明已儲存（收據：`TestResults/DRUM-04L-TF/asc-testflight-distribution.json`）。
  - **內部群組 `本人試玩` 保留版本**：`["9", "10", "11", "12", "13", "18", "19", "20", "21", "22", "23", "24"]`（**Build 21／22／23 皆完整保留對照**）。
- **尚未宣告完成（Not Claimed / Pending）**：
  - `L9` 真機 60 FPS／frame-time 量測、Build 24 vs Build 23 真機對照與兒童 GX-05 8 項體驗驗收（**PENDING**）
  - AI 美術素材商用授權確認（**PENDING**）

Status：TESTFLIGHT_OWNER_TRIAL_AVAILABLE（L0–L8 完成且 Build 24 已於 TestFlight「本人試玩」進入 IN_BETA_TESTING，保留 Build 21／22／23 對照；L9 真機與兒童體驗驗收 PENDING，暫停新增開發）
