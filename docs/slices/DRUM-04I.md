# DRUM-04I — 森林樂團成員美術與舞台演出改善（Forest Band Members）

## 決策與基準

2026-12-09 owner 實機試玩 TestFlight Build 19（`0.1.0 (19)`，`6992f69`）後確認：
- 整體深色夜間舞台配色、UI 風格一致性、HUD 資訊層級與主角恐龍明顯改善，接受目前方向。
- 兩項明確視覺缺點需在進入正式關卡整合前補齊：
  1. **四隻森林朋友仍為粗糙幾何剪影且停在底部音符區旁**：改以現有主角恐龍為唯一美術風格基準，將四隻森林朋友升級為真正的樂團成員，採簡化 3 部件透明 PNG 骨架，並移至主角兩側的上方演出區。
  2. **漏拍提示重複與換行不自然**：中央提示「漏拍 · 接下\n一拍」在窄寬度斷行且與軌道「漏了」重複，需同步整理為簡短單行提示。

動態分軌加樂器音軌列為後續獨立 Slice，不在本輪修改音訊核心或伴奏同步。

## 統一美術契約（DRUM-04I0，不可改）

- **唯一風格基準**：[HomeDinosaur](../../BeatLab/Resources/Assets.xcassets/HomeDinosaur.imageset/artwork.png) 與 DRUM-03 主角恐龍（`art-source/DRUM-03/`）。
  - 扁平向量卡通、圓潤厚實兒童向比例、**無黑色外框線**（僅以色塊與柔和明暗分界）、乾淨邊緣、深色夜間舞台無白邊。
  - 不像任何現有商業角色；畫布無地板、陰影、文字或浮水印。
- **四位樂團成員與辨識色系**（與主角中綠色 `#5FD37A` 區隔，在深紫夜間舞台 `#1F1C3D` 上各自清楚可辨）：
  | 順序 | 成員 | 樂器與節拍動作 | 主色系 | 舞台位置（上方演出區） |
  | --- | --- | --- | --- | --- |
  | 0 | 三角龍（`Triceratops`） | 木琴手：敲擊木琴、輕微點頭 | 暖青藍（`#4CC9D0`）配金黃角／奶油肚 | 主角左側翼（靠近左鼓外側） |
  | 1 | 翼龍（`Pterodactyl`） | 沙鈴手：左右搖動沙鈴、輕盈擺動 | 暖金黃（`#FFD15C`）配柔橘翼膜 | 主角左上方空中翼 |
  | 2 | 甲龍（`Ankylosaurus`） | 鈴鼓手：節拍輕敲鈴鼓、輕微點頭 | 暖珊瑚橘（`#FF8E5E`）配奶油肚與暖棕背甲 | 主角右側翼（靠近右鼓外側） |
  | 3 | 長頸龍（`Brachiosaurus`） | 弦樂手：撥奏小烏克麗麗、輕輕搖擺 | 柔薰衣草紫（`#A58BFF`）配奶油肚與柔粉斑點 | 主角右上方翼 |
- **每隻 3 部件透明 PNG 規格**（皆 `1024×1024` RGBA、四角 alpha = 0、同原點疊合偏移 0 px）：
  - `Band<Member>Base.png`：角色主體＋友善中性表情（不含可擺動的樂器／演奏手部件）
  - `Band<Member>Happy.png`：同位置同外框角色主體＋開心笑眼彎弧表情（加入瞬間／高能量切換）
  - `Band<Member>Instrument.png`：獨立可隨節拍擺動的樂器與演奏手臂部件（於固定轉軸依音訊 `beatPhase` 擺動）
- **降級保護**：缺任一部件時 `ForestBandMemberRig.make(...)` 回傳 `nil`，舞台自動退回原有幾何剪影，不造成壞掉畫面。

## Slice 切分與執行順序

1. **DRUM-04I0**（前置）：契約、預登錄 `ForestBandMemberRig.swift`／`ForestBandMemberRigTests.swift`、`project.pbxproj`、路由確認。
2. **DRUM-04I1**（三角龍試作門檻）：先產出並目視驗證三角龍 3 張透明 PNG 與擺動模擬，確認風格與品質達標。
3. **平行階段**：
   - `DRUM-04I2`（翼龍 3 張透明 PNG，`art-source/DRUM-04I/pterodactyl/`）
   - `DRUM-04I3`（甲龍 3 張透明 PNG，`art-source/DRUM-04I/ankylosaurus/`）
   - `DRUM-04I4`（長頸龍 3 張透明 PNG，`art-source/DRUM-04I/brachiosaurus/`）
   - `DRUM-04I5`（Codex 獨立 worktree：實作 `BeatLab/Views/ForestBandMemberRig.swift` 與 `BeatLabTests/ForestBandMemberRigTests.swift`）
   - `DRUM-04I6`（Codex 獨立 worktree：實作 `BeatLab/Views/DrummerRhythmScene.swift` 上方樂團配置／登場與節拍動畫，以及 `BeatLab/Views/DrummerStageView.swift` 漏拍提示去重與單行換行修正）
4. **DRUM-04I7**（整合與驗收）：匯入 12 張 PNG 至 `Assets.xcassets/Band*.imageset`、合併 I5/I6、完整 Core／App／UI 回歸與模擬器實景截圖目視檢查、封存 Release Build 20（`0.1.0 (20)`）並內部測試分發至「本人試玩」。

## 嚴格禁止

- 不修改 `Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、`BeatLab/App/**`（保留既有 75% 加入門檻、音訊伴奏、判分、星星與存檔權威）。
- 不新增付費 API、不擴充其他九關、不新增治理框架、不開放外部 TestFlight 或送審 App Store。

## 進度與驗證紀錄（2026-12-09）

- **DRUM-04I0**（`2a58fb8`）：DONE — 契約凍結、`ForestBandMemberRig.swift`／`ForestBandMemberRigTests.swift` 預登錄、`project.pbxproj` 與 `PLAN.md` 同步。
- **DRUM-04I5**（`5e6b9fb`，Codex `gpt-6.1-terra` / `medium` 獨立 worktree）：DONE — 共用 3 部件 `ForestBandMemberRig`（確定性節拍擺動、登場放大、開心表情切換、Reduce Motion 歸零、缺件降級）與 6 項單元測試。
- **DRUM-04I6**（`6e34e63`，Codex `gpt-6.1-terra` / `medium` 獨立 worktree）：DONE — 4 位森林朋友移至上方演出區、接入 `ForestBandMemberRig` 與幾何備援、漏拍提示去重改為單行膠囊 `接下一拍`；整合目視截圖發現 `friend.1`/`friend.3` 與頂部進度燈／`1 & 2 &` 重疊後已下修安全邊距並補上邊界回歸測試。
- **DRUM-04I1**（三角龍試作門檻，owner 已接受方向；`33291b7`、`ff6a1cc`）：DONE — 已產出並目視驗證 3 張 1024×1024 透明無白邊 PNG（`art-source/DRUM-04I/triceratops/BandTriceratops{Base,Happy,Instrument}.png`），以連通分量清零所有 44 個邊緣殘留像素（`components = 1`），並將木琴棒待機與擊打角度對準黃色木琴鍵（實測轉軸 `(0.393, 0.426)`、敲擊 `-0.45 rad` / `-26°`）；正式來源與轉軸紀錄存於 `art-source/DRUM-04I/manifest.json`，已匯入 `Assets.xcassets/BandTriceratops*.imageset`（SHA-256 一致）。
- **DRUM-04I6b**（`cf8ed3e`，Codex `gpt-6.1-terra` / `medium` 獨立 worktree）：DONE — `GameResultView` 改為重用真實 `ForestBandMember` 恐龍與樂器素材（缺圖時自動降級至原圖示，三角龍已即時生效）；補齊 4 位成員同時加入（`joined = 4`）、緊湊螢幕（`320×420`）與標準螢幕（`390×600`）、最大字級、120 BPM 快速連打、暫停凍結與 Reduce Motion 測試，並修正最大字級頂部小尺寸縮放避免裁切。
- **可獨立執行之完整回歸（已執行）**：`BeatLabCore` `swift test` **59/59 PASS**；無負載完整 `BeatLabTests` **173/173 單次全綠 PASS**（0 失敗）；鼓手 UI 測試（含最大字級）**3/3 PASS**；保護邊界（`Sources/`、`BeatLab/Audio/`、`BeatLab/App/`、`ai-governance-framework/`、`AGENTS.base.md`）**0 diff**。
- **DRUM-04I2～I4**（翼龍／甲龍／長頸龍美術）：PENDING_ART — 依 owner 指示改以 Google Flow（搭配既有 AI Pro 額度、維持關閉 AI credit overages、不開付費 API）單圖生成，Prompt 已改為 `original character intended for use in a commercial mobile game`（商用授權仍保留獨立核對追蹤）。
- **DRUM-04I7**（全員匯入、實測各自轉軸、完整回歸與 Build 20 TestFlight）：PENDING（待 I2～I4 三張原圖到位後接續）。

Status：IN_PROGRESS（DRUM-04I0 / I1 / I5 / I6 / I6b 與完整 Core 59 + App 173 + UI 3 回歸均已通過；等待 I2～I4 三張原圖後進入 I7 與 Build 20）
