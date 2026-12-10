# DRUM-05 — Product Redesign（從工程介面進化為真正的森林音樂會遊戲）

- **基準**：`product-alpha/drummer-stage` HEAD `109c068`（Build 24 `0.1.0 (24)`，`a2945dea-ec38-4ed4-bd1e-f7c15d1ded9c`，保留 Build 24 之 `0.00 pt` 零跳動容器穩定性與 259 項工程回歸成果；產品體驗判定為 **FIX**）。
- **核心設計原則**：不再「工程介面 → 貼恐龍 → 調排版」，改採 **Design Gate 先行**：先修 P0 角色截斷缺陷（`05A`），完成成熟節奏遊戲 Art Direction 研究（`05B`），產出**三套真正不同世界觀與構圖的完整遊戲設計稿**（使用真實 BeatLab 透明恐龍 PNG，與 Build 24 直接並排比較，`05C`），**經 Owner 明確選定方向通過 Design Gate 後**，才啟動 `05D～05H` 實作與 Build 25。
- **本輪授權範圍**：**僅執行 `DRUM-05A`、`DRUM-05B`、`DRUM-05C`，於 Owner Design Gate 停下**（不建置／不上傳 Build 25、不提前進入 `05D～05H`）。

## Slice 切分

| Slice | 工作內容 | 優先級 | 本輪狀態 |
| --- | --- | --- | --- |
| **DRUM-05A** | 修正 `1.28×1.28=1.64×` 雙重縮放＋`+18pt` 跳躍造成長頸龍頭部截斷之 P0 缺陷，建立逐幀動態邊界測試，移除重複全員到齊文字 | P0 | **執行中（本輪）** |
| **DRUM-05B** | 成熟音樂遊戲 Art Direction 與構圖研究（《太鼓之達人》、《Muse Dash》、《Sackboy》、《DrumDrum》對照五大根本改變） | P0 | **執行中（本輪）** |
| **DRUM-05C** | 使用真實 BeatLab 恐龍 PNG 素材產出**三套完全不同風格與構圖之完整遊戲設計稿（A／B／C）**，並附 4/4 全員高潮過場示意，與 Build 24 直接對照送審 **Owner Design Gate** | P0 | **執行中（本輪）** |
| **DRUM-05D** | 依 Owner 選定設計稿製作正式森林場景與操作元件美術 | P1 | **HOLD（待 Design Gate 核准）** |
| **DRUM-05E** | 重建舞台構圖、景深、統一光影與去圓圈角色整合 | P1 | **HOLD** |
| **DRUM-05F** | 重建融合場景之節奏軌道與立體打擊鼓面 | P1 | **HOLD** |
| **DRUM-05G** | 完整開場、演奏、最後一拍淡出軌道→全員大合奏高潮與結算演出 | P1 | **HOLD** |
| **DRUM-05H** | Build 25 真機動態畫面、Engineering Gate 與兒童 GX-05 體驗驗收 | Gate | **HOLD** |

## 保護邊界（嚴格 0 diff）

- `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、`BeatLab/App/PracticeStore.swift`、75% 加入門檻、判分／星星／存檔、正式九關課程、`ai-governance-framework/**`、`AGENTS.base.md`、現有恐龍角色 PNG 素材。
- 維持關閉付費 AI API 與 Credit Overages。

Status：IN_PROGRESS（執行 DRUM-05A～C，完成後停於 Owner Design Gate）
