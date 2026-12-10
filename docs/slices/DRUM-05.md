# DRUM-05 — Product Redesign（從工程介面進化為真正的森林音樂會遊戲）

- **基準**：`product-alpha/drummer-stage` HEAD `109c068`（Build 24 `0.1.0 (24)`，`a2945dea-ec38-4ed4-bd1e-f7c15d1ded9c`，保留 Build 24 之 `0.00 pt` 零跳動容器穩定性與 259 項工程回歸成果；產品體驗判定為 **FIX**）。
- **核心設計原則**：不再「工程介面 → 貼恐龍 → 調排版」，改採 **Design Gate 先行**：先修 P0 角色截斷缺陷（`05A`），完成成熟節奏遊戲 Art Direction 研究（`05B`），產出**三套真正不同世界觀與構圖的完整遊戲設計稿**（使用真實 BeatLab 透明恐龍 PNG，與 Build 24 直接並排比較，`05C`），**經 Owner 明確選定方向通過 Design Gate 後**，才啟動 `05D～05H` 實作與 Build 25。
- **本輪授權範圍（2026-12-10 Conditional GO）**：Owner 有條件通過 **B+（星光樹屋奇幻音樂節＋木質皮革鼓面）** 美術方向，授權執行 **`DRUM-05C4`**（局部規格精修）、**`DRUM-05D`**（正式場景／樹葉／鼓面素材匯入）、**`DRUM-05E`**（舞台重構、光影接地、側邊樹叢探頭夥伴、精簡恐龍頭像 HUD）與 **`DRUM-05F`**（青藍／暖橘雙色透視軌道、立體鼓面按壓與判分分層回饋），完成後**強制停於 Dynamic Design Gate（Gate 1）**，以**實際 iOS 模擬器動態錄影**（而非僅靜態截圖）送審；**`DRUM-05G1`、`DRUM-05G2`、`DRUM-05H` 與 Build 25 TestFlight 上傳均維持 HOLD**，待 Gate 1 通過後再執行。

## Slice 切分

| Slice | 工作內容 | 優先級 | 目前狀態 |
| --- | --- | --- | --- |
| **DRUM-05A** | 修正 `1.28×1.28=1.64×` 雙重縮放＋`+18pt` 跳躍造成長頸龍頭部截斷之 P0 缺陷，建立逐幀動態邊界測試，移除重複全員到齊文字 | P0 | **完成（聚焦測試通過，真機待驗）** |
| **DRUM-05B** | 成熟音樂遊戲 Art Direction 與構圖研究（《太鼓之達人》、《Muse Dash》、《Sackboy》、《DrumDrum》對照五大根本改變） | P0 | **完成** |
| **DRUM-05C** | 使用真實 BeatLab 恐龍 PNG 素材產出三套風格設計稿（A／B／C）與 Build 24 四欄對照 | P0 | **完成** |
| **DRUM-05C2** | **B+ 混合設計與構圖精修**：B 星光樹屋＋A 木質鼓面、縮減天空、1:1 比例恐龍、青藍／暖橘雙色透視軌道、固定回饋橋區、同狀態控制對照 Build 24（設計尺寸下 1.32× 數學邊界檢查通過） | P0 | **完成（已納入 743007c；含 9 檔／8 張不重複內容，Master 與 Stage 2 同 blob）** |
| **DRUM-05C3** | **B+ 五階段完整遊戲設計稿（真實恐龍素材）**：開場倒數、正式演奏、夥伴加入瞬間、最後一拍後全員合奏高潮、統一星光結算頁 | P0 | **完成（已納入 743007c；合成腳本已歸檔於 `docs/design/drum05-mockups/scripts/`）** |
| **DRUM-05C4** | **B+ 動態實作規格精修（局部收斂，不再大量產靜態稿）**：(1) 恐龍暖色輪廓光＋接地陰影＋舞台反射光融合、(2) 未加入夥伴改為舞台側邊／樹叢探頭等待登場而非全身幽靈半透明、(3) 精簡上方 HUD 以四隻恐龍小頭像與下一位邀請進度為主、(4) 區分鼓面按壓回饋與 Perfect／Good／Extra／Miss 判分回饋、(5) 定義 05G1／05G2 鏡頭推進高潮與 0/4～4/4 差異化結算契約 | P0 | **完成** |
| **DRUM-05D** | 製作與匯入 B+ 正式場景底圖（`DrummerStageTreehouseBg`）、舞台前景樹叢（`DrummerStageFoliageLeft/Right`）與立體木質鼓面素材（`DrummerDrumShellLeft/Right`、`DrummerDrumHeadLeft/Right`、`DrummerMiniDrumLeft/Right`）至 `Assets.xcassets`，保存生成腳本與來源 manifest（零付費 API） | P0 | **完成（`fa14727`，9 組 `@3x` imageset）** |
| **DRUM-05E** | 舞台重構、全螢幕無外框融合、恐龍光影接地、側邊樹叢探頭等待→彈跳登場、精簡恐龍頭像 HUD，維持 Build 24 零排版跳動（`0.00 pt`） | P0 | **完成（本輪已整合驗證）** |
| **DRUM-05F** | 重建青藍／暖橘雙色透視節奏軌道、深度縮放 3D 音符、立體木質鼓面與分層打擊手感（按壓壓縮、Perfect 金色柔光震波＋主角同步敲鼓、Good 柔環、Miss 淡出、固定不干擾音符回饋區） | P0 | **完成（本輪已整合驗證）** |
| **Gate 1** | **Dynamic Design Gate（強制停下審查）**：全套回歸驗證＋**實際模擬器動態錄影**（開場→倒數→演奏→打擊手感→夥伴探頭與加入），送交 Owner 審查動態體驗 | Gate | **AWAITING_OWNER_GATE1（本輪停於此處）** |
| **DRUM-05G1** | 夥伴登場動畫強化與動態聲部加入演出精修 | P1 | **HOLD（待 Gate 1 通過）** |
| **DRUM-05G2** | 最後一拍完成後鏡頭推進全員合奏高潮（五恐龍站上放大木舞台）與 0/4～4/4 差異化結算體驗（不改 Core 判分／星星） | P1 | **HOLD（待 Gate 1 通過）** |
| **DRUM-05H** | 完整工程回歸、真機效能量測與兒童自然試玩驗收（Build 25 TestFlight 另行授權） | Gate | **HOLD（待 Gate 1 通過）** |

## 保護邊界（嚴格 0 diff）

- `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、`BeatLab/App/PracticeStore.swift`、75% 加入門檻、判分／星星／存檔、正式九關課程、`ai-governance-framework/**`、`AGENTS.base.md`、現有恐龍角色 PNG 素材。
- 維持關閉付費 AI API 與 Credit Overages。

## 本輪完成證據（DRUM-05A～C，停於 Owner Design Gate）

- **`DRUM-05A`（P0 截斷缺陷修復與逐幀動態邊界測試）**：
  - 根因證實：Build 24 外層 `friend` 節點放大 `1.28×`＋`+18pt` 跳躍與內層 `ForestBandMemberRig.bodyGroup` 放大 `1.32×`＋`+15pt` 疊加為 `1.69×`＋`+37pt`，導致右上角長頸龍頭部越過舞台上緣截斷。
  - 修復：移除外層重複縮放與跳躍、保留 `ForestBandMemberRig` 單層受控彈跳（`maxEntranceScale = 1.32`、`maxVerticalLiftRatio = 0.20`），於 `DrummerStageLayout` 依峰值動畫尺寸預留頂部與左右安全空間，於 `updateConcert` 加設高度夾限防線，並去重 HUD 與舞台重複之「森林樂團全員到齊！」文案。
  - 驗證：Core **59/59 PASS**、`DrummerStageEvolutionTests`（含全新逐幀峰值邊界測試 `testAllBandMembersStayStrictlyInsideStageBoundsAcrossPeakEntranceAndBeatFrames`，涵蓋 `320×420` 與 `390×600` × 4 夥伴 × 10 個峰值時間點）、`DrummerStagePolishTests`、`DrummerRigTests`、`ForestBandMemberRigTests`、`DrummerConcertProgressTests` **全數通過，零新增警告**；保護邊界（`Sources/`、`BeatLab/Audio/`、`BeatLab/App/`、素材與正式九關）**0 diff**。
- **`DRUM-05B`（成熟遊戲 Art Direction 研究）**：完成 [`docs/design/DRUM-05-art-direction.md`](../design/DRUM-05-art-direction.md)。
- **`DRUM-05C`（三套真實恐龍素材完整設計稿與 Build 24 對照）**：
  - 方向 A（暖木營火森林劇場）：`docs/design/drum05-mockups/drum05c_design_a_lantern_amphitheater.png`
  - 方向 B（星光樹屋奇幻音樂節）：`docs/design/drum05-mockups/drum05c_design_b_starlit_treehouse.png`
  - 方向 C（陽光林間派對大舞台）：`docs/design/drum05-mockups/drum05c_design_c_golden_carnival.png`
  - 4/4 全員大合奏高潮（空軌淡出）：`docs/design/drum05-mockups/drum05c_encore_4of4_climax.png`
  - Build 24 vs A/B/C 四欄並排比較圖：`docs/design/drum05-mockups/drum05c_side_by_side_comparison.png`
- **`DRUM-05C2`（B+ 混合構圖精修與同狀態控制對照 Build 24）**：
  - 以 B 星光樹屋奇幻音樂節為世界觀基底＋A 立體木框皮革鼓面；裁切上方多餘天空使樹屋舞台上移擴大，主角恐龍放大至 `465px`、四位夥伴保持 **100% 原始 1:1 比例（無水平壓縮）** 站於木製露台。
  - 左右透視軌道明確分色（左軌青藍＋右軌暖橘＋星光金中線），鼓面整合對應顏色落點目標環與柔光金色震波；`Perfect!` 與 `6 連擊` 移至舞台與軌道交界的固定回饋橋區，不干擾音符視線。
  - 動態邊界與 iOS Safe Area 驗證（`1206×2622` @3x，頂部 HUD 下緣 `y=340`、左右邊界 `>= 12px`、底部 Home Indicator 保留 `y >= 2520`）：四位夥伴在靜止與 `1.32×` 縮放＋`+20%` 抬升峰值下皆嚴格留於舞台內（峰值左／右／頂邊距：翼龍 `18/648/149`、長頸龍 `739/54/105`、三角龍 `18/771/363`、甲龍 `710/16/421` px）。
  - 交付圖：`docs/design/drum05-mockups/drum05c2_controlled_vs_build24.png`（嚴格控制相同狀態：`0/4`、`命中 1/32`、`60 BPM`、相同右軌 5 顆音符排列）、`docs/design/drum05-mockups/drum05c2_bplus_controlled_same_state.png`、`docs/design/drum05-mockups/drum05c2_bplus_master.png`。
- **`DRUM-05C3`（B+ 五階段完整遊戲流程設計稿，真實恐龍素材）**：
  - 1. 開場與倒數（零跳動固定容器＋浮層倒數）：`docs/design/drum05-mockups/drum05c3_stage1_opening_countin.png`
  - 2. 正式演奏（雙色透視軌道＋固定回饋橋區）：`docs/design/drum05-mockups/drum05c3_stage2_playing.png`
  - 3. 夥伴加入瞬間（甲龍彈跳＋金光音符＋非阻斷回饋條，軌道維持不中斷）：`docs/design/drum05-mockups/drum05c3_stage3_member_join.png`
  - 4. 最後一拍完成後全員合奏高潮（僅於曲目最後一拍判定完成後才淡出軌道，鏡頭放大聚焦木製樹屋舞台與五隻恐龍主角，無大字卡空白區）：`docs/design/drum05-mockups/drum05c3_stage4_encore_climax.png`
  - 5. 統一星光音樂會結算與重新挑戰（真實五恐龍慶祝橫幅＋三金星＋真實成員與成績卡＋大按鈕）：`docs/design/drum05-mockups/drum05c3_stage5_result.png`
  - 五階段並排總覽：`docs/design/drum05-mockups/drum05c3_five_stages_overview.png`
- **`DRUM-05C4～05F`（B+ 正式實機架構實作，停於 Dynamic Design Gate / Gate 1）**：
  - `05D`（`fa14727`）：匯入 9 組 `@3x` 正式素材至 `Assets.xcassets`（`DrummerStageTreehouseBg`、`DrummerStageFoliageLeft/Right`、`DrummerDrumShellLeft/Right`、`DrummerDrumHeadLeft/Right`、`DrummerMiniDrumLeft/Right`），完整可重現腳本與 SHA-256 manifest 存於 `art-source/DRUM-05D/`，設計稿合成腳本歸檔於 `docs/design/drum05-mockups/scripts/`。
  - `05E`：更新 `ConcertStageTheme` 為星光森林色票；`PracticeComparisonView` 全螢幕鋪設星光樹屋底圖（零紫框）；`DrummerStageView` 移除外框並將 HUD 四圓點升級為真實恐龍小頭像；`ForestBandMemberRig` 與 `DrummerStageBackdrop` 改為暖色林間光影接地。
  - `05F`：`DrummerStageLayout` 新增透視軌道座標與探頭站位公式；`DrummerRhythmScene` 實作青藍／暖橘雙色透視軌道＋深度縮放 3D 音符、立體雕刻木框鼓面＋獨立鼓皮按壓壓縮、前景樹叢探頭等待（`z=0.25 < 0.55`）→ 加入時躍上舞台（`z=0.65/0.85 > 0.55`）、分層按壓／Perfect 柔光金環／Good／Extra／Miss 回饋與固定中央回饋橋區。
  - 工程與動態證據：Core **59/59 PASS**、全套 App 回歸 **199/199 覆蓋 PASS**（含更新透視起點之 `RhythmPrototypeTests` 15/15 與新增 `testBPlusPerspectiveHighwayPeekingBandAndTactileDrumContracts`）、鼓手 UI 測試 **3/3 PASS**（含最大字級 AX5 實測與零寫入驗證）、Demo→Playing 實測垂直位移 **`0.00 px`（`0.00 pt`）**、保護路徑（`Sources/`、`BeatLab/Audio/`、`BeatLab/App/`、`lessons.json`、其餘九關、既有恐龍素材與治理框架）**0 diff**。
  - Gate 1 實機模擬器動態錄影與實景截圖：`docs/design/drum05-gate1/drum05_gate1_live_simulator_compact.mp4`、`docs/design/drum05-gate1/drum05_gate1_live_keyframes.png`、`docs/design/drum05-gate1/gate1_live_*.png`（完整 60fps 原始錄影保留於本機 artifact）。
- **Gate 1 TestFlight 實機預覽候選（經 Owner 2026-12-10 明確授權）**：
  - 封存路徑：`TestResults/DRUM-05-Gate1-TF/BeatLab.xcarchive`（`ARCHIVE SUCCEEDED`、`com.gavin0099.beatlab`、`0.1.0 (25)`、來源 App commit `54c9eef`、`Assets.car` 含 27 組恐龍／樂團／星光樹屋／前景樹叢／立體木質鼓面素材）。
  - **Build ID**：`506593a4-f23a-4b24-b489-4013b378daee`
  - **App Store Connect 狀態**：`processingState = VALID`、`usesNonExemptEncryption = false`、`internalBuildState = IN_BETA_TESTING`、`externalBuildState = NOT_APPLICABLE`、繁體中文測試說明已儲存（收據：`TestResults/DRUM-05-Gate1-TF/asc-testflight-distribution.json`）。
  - **內部群組 `本人試玩` 保留版本**：`["9", "10", "11", "12", "13", "18", "19", "20", "21", "22", "23", "24", "25"]`（Build 21～24 完整保留對照）。
  - **同步內嵌影片留言**：[Issue #5 Gate 1 預覽](https://github.com/Gavin0099/BeatLab/issues/5#issuecomment-7583549915)、[Issue #7 MUSIC-01 M3 盲聽](https://github.com/Gavin0099/BeatLab/issues/7#issuecomment-7583550268)。
- **仍維持 HOLD（未啟動）**：`DRUM-05G1`（鏡頭推進高潮）、`DRUM-05G2`（5 階結算）、`DRUM-05H`（完整最終驗收）與 `MUSIC-01 M4–M8`（新音樂整合）；靜候 Owner 真機試玩 Build 25 與 M3 盲聽後決定。

Status：GATE1_TESTFLIGHT_TRIAL_AVAILABLE（DRUM-05C4～05F 已以 Build 25 於 TestFlight「本人試玩」進入 IN_BETA_TESTING 供真機試玩，Build 21～24 保留對照；05G1／05G2／05H 與 MUSIC-01 M4–M8 仍維持 HOLD）
