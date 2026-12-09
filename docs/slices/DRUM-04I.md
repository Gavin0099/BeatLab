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

Status：IN_PROGRESS（DRUM-04I0 完成，進入 DRUM-04I1 三角龍試作）
