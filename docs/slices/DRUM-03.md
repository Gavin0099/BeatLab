# DRUM-03 — 部件式恐龍鼓手（第三關 proof of concept）

## 決策

Owner 2026-12-09 指示：把第三關目前粗糙的恐龍鼓手，換成由透明 PNG 部件組成的 rigged 角色。這一刀只做第三關、只做一隻恐龍，用來驗證「換成像樣的美術會不會明顯更好」，之後才做 4 位森林朋友。
- **美術來源**：由 owner 在 Google Flow 用 Nano Banana 3 自行生成（owner 現有的 Google AI Pro；不接 API、不買其他付費服務，額外成本 NT$0）。
- **處理方式**：手動處理。不做自動化素材 pipeline，也不做素材 validator。
- **範圍控制**：先只做一隻恐龍。只有在 owner 判斷它「明顯比 build 17 好」之後，才開始做森林朋友。

## 不能動的地方

不碰音訊時序、匹配、計分、星星、存檔、課程資料（lessons.json）、其他九關。不改 `Sources/BeatLabCore`、DSP、TimingSession。
動畫不使用 wall-clock：pose 只由輸入（命中、判定結果、示範小節進度）決定，暫停、重播、Reduce Motion 才能維持確定性。

## 美術契約（固定，不可改）

部件（`DrummerRigPart` 的 raw value，同時是檔名與 asset 名稱）：

| 部件 | 內容 |
| --- | --- |
| `DrumDinoBody` | 坐姿的軀幹＋雙腿＋尾巴；沒有頭、沒有手臂 |
| `DrumDinoHead` | 頭，表情中性 |
| `DrumDinoHeadHappy` | 頭，開心（打得好／perfect 之後） |
| `DrumDinoHeadOops` | 頭，漏拍時的俏皮表情（不是難過、不可怕） |
| `DrumDinoArmLeft` | 左手臂，手握鼓棒，舉起的「準備」姿勢 |
| `DrumDinoArmRight` | 右手臂，手握鼓棒，舉起的「準備」姿勢 |

規則：
- 每個部件都是透明背景 PNG，且在**同一個正方形畫布**上（建議 1024x1024）。
- 各部件的位置要讓「所有部件在同一原點疊起來」就是完整角色。
- Pivot（正規化畫布座標，x 向右、y 向上）：頸部 (0.50, 0.60)；左肩 (0.36, 0.50)；右肩 (0.64, 0.50)；身體底部中心 (0.50, 0.08)。這些數值可在程式中調整（`BeatLab/Views/DrummerRig.swift` 的 `DrummerRigLayout`）。
- 缺任何一個部件，遊戲會自動退回目前的舊 mascot，不會出現壞掉的舞台。

## 動畫（程式端，平行實作）

- 命中時對應的手臂繞肩膀旋轉；命中時身體 squash、頭部 bob。
- good／perfect 之後頭換成 Happy；漏拍之後換成 Oops；其餘為中性。
- 示範小節由同一組手臂驅動。
- Reduce Motion 開啟時，取消 bob 與揮動。

介面見 `BeatLab/Views/DrummerRig.swift`：`DrummerRigPart`、`DrummerRigPose`、`DrummerRig.make(height:texture:)`（缺部件回傳 nil）、`apply(_:reduced:)`。

## Owner 工作流程

1. 依 `docs/art/DRUM-03-flow-prompts.md` 在 Flow 生成整隻角色，再拆成 6 個部件。
2. 依該文件的檢查表逐張目視確認。
3. 匯出 6 個 PNG（檔名 = 部件 raw value + `.png`），放進同一個資料夾，把路徑交給 Claude。
4. Claude 匯入 `Assets.xcassets`、調整 pivot、打包新 build。

## 驗收

由 owner 與孩子在同一支手機上比較 build 17 與新 build。自動化測試、截圖、AI 自評都不能拿來宣告「更好」。工程面只確認：缺部件時會退回舊 mascot、不能動的範圍沒有變動。

## 風險

- **Nano Banana 3 尚未確認已開放到 owner 的帳號**；若沒有，改用帳號上可用的最新模型，流程不變。
- **圖層拆分的對位尚未測試**：模型拆出來的各部件可能位置、尺寸漂移，見提示文件的 fallback。
- **第三方 IP／肖像**：角色不得像任何現有商業角色；提示詞不要提到任何角色或作品名。
- **授權條款**：需確認 Google 對生成圖片的條款是否允許商用於 App Store 上架。這件事尚未查證，上架前要由 owner 確認。

## 結果

- 程式端部件骨架已實作（Codex 實作，sandbox 無法編譯；整合後由 Claude 編譯測試）：`DrummerRig` 組裝六個部件、依擊打旋轉手臂、身體擠壓與頭部彈跳、三種表情切換；示範小節共用同一套手臂；Reduce Motion 下不擺動。缺任何一張圖就自動退回舊 mascot。
- 本機證據（iPhone 模擬器）：App 單元測試 148 個（含新的 DrummerRigTests 4 個）在整合修正後通過；示範→正式挑戰 UI 測試通過。Core、音訊、判定、計分、存檔、課程資料未改。
- 尚未有美術：owner 依 `docs/art/DRUM-03-flow-prompts.md` 在 Flow 產生六張部件圖。對位點、手臂旋轉幅度、與鼓的相對位置都要等真圖進來後再調。沒有任何生成圖、截圖或孩子試玩證據。

Status：IN_PROGRESS
