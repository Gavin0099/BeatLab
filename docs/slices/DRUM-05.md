# DRUM-05 — Product Redesign（從工程介面進化為真正的森林音樂會遊戲）

- **基準**：`product-alpha/drummer-stage` HEAD `109c068`（Build 24 `0.1.0 (24)`，`a2945dea-ec38-4ed4-bd1e-f7c15d1ded9c`，保留 Build 24 之 `0.00 pt` 零跳動容器穩定性與 259 項工程回歸成果；產品體驗判定為 **FIX**）。
- **核心設計原則**：不再「工程介面 → 貼恐龍 → 調排版」，改採 **Design Gate 先行**：先修 P0 角色截斷缺陷（`05A`），完成成熟節奏遊戲 Art Direction 研究（`05B`），產出**三套真正不同世界觀與構圖的完整遊戲設計稿**（使用真實 BeatLab 透明恐龍 PNG，與 Build 24 直接並排比較，`05C`），**經 Owner 明確選定方向通過 Design Gate 後**，才啟動 `05D～05H` 實作與 Build 25。
- **本輪授權範圍**：**僅執行 `DRUM-05A`、`DRUM-05B`、`DRUM-05C`，於 Owner Design Gate 停下**（不建置／不上傳 Build 25、不提前進入 `05D～05H`）。

## Slice 切分

| Slice | 工作內容 | 優先級 | 本輪狀態 |
| --- | --- | --- | --- |
| **DRUM-05A** | 修正 `1.28×1.28=1.64×` 雙重縮放＋`+18pt` 跳躍造成長頸龍頭部截斷之 P0 缺陷，建立逐幀動態邊界測試，移除重複全員到齊文字 | P0 | **完成（聚焦測試通過，真機待驗）** |
| **DRUM-05B** | 成熟音樂遊戲 Art Direction 與構圖研究（《太鼓之達人》、《Muse Dash》、《Sackboy》、《DrumDrum》對照五大根本改變） | P0 | **完成** |
| **DRUM-05C** | 使用真實 BeatLab 恐龍 PNG 素材產出**三套完全不同風格與構圖之完整遊戲設計稿（A／B／C）**，並附 4/4 全員高潮過場示意，與 Build 24 直接對照送審 **Owner Design Gate** | P0 | **完成（Owner 評選採用 B+ 方向，Design Gate 維持 HOLD）** |
| **DRUM-05C2** | **B+ 混合設計與構圖精修**：以 B 星光樹屋奇幻音樂節為主＋A 木質皮革鼓面；縮減上方天空留白、擴大舞台與恐龍占比、左右雙色（青藍／暖橘）透視軌道與鼓面對齊落點、固定不干擾音符之回饋區、相同遊戲狀態控制變因對照 Build 24，並驗證 iOS Safe Area 與動態角色邊界 | P0 | **執行中（本輪）** |
| **DRUM-05C3** | **B+ 五階段完整遊戲設計稿（真實恐龍素材）**：(1) 開場與倒數（零跳動固定容器）、(2) 正式演奏、(3) 夥伴加入瞬間、(4) 最後一拍完成且判定結束後鏡頭聚焦全員合奏高潮（無大字卡空白區）、(5) 統一星光音樂會結算與重新挑戰 | P0 | **執行中（本輪）** |
| **DRUM-05D** | 依 Owner 核准之 B+ 設計稿製作正式森林場景與操作元件美術 | P1 | **HOLD（待 Owner Design Gate 核准）** |
| **DRUM-05E** | 重建舞台構圖、景深、統一光影與去圓圈角色整合 | P1 | **HOLD** |
| **DRUM-05F** | 重建融合場景之節奏軌道與立體打擊鼓面 | P1 | **HOLD** |
| **DRUM-05G** | 完整開場、演奏、最後一拍淡出軌道→全員大合奏高潮與結算演出 | P1 | **HOLD** |
| **DRUM-05H** | Build 25 真機動態畫面、Engineering Gate 與兒童 GX-05 體驗驗收 | Gate | **HOLD** |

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
- **本輪不執行（HOLD）**：`DRUM-05D～05H` 實作、Build 25 建置與 TestFlight 上傳，靜候 Owner Design Gate v2 核准 B+ 方向。

Status：AWAITING_OWNER_DESIGN_GATE_V2（DRUM-05A～C3 完成，待 Owner 核准 B+ 設計稿通過 Design Gate 後才啟動 05D～H 與 Build 25）
