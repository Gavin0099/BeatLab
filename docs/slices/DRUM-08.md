# DRUM-08 — Product Experience Unification & Scalable Design System（300×）

規格來源：GitHub Issue #8（owner 2026-12-11 真機回饋）。本檔是工程契約與本輪結果；完整 slice map、Gate 門檻與 300× 衡量方式以 Issue #8 為準，不在此重複。

## 本輪範圍（owner 2026-12-11 授權）

只執行 **08A → 08B ＋ 08C**，停在 **Design Gate**。08D～08K 未授權。

- 基準：`product-alpha/drummer-stage` @ `baf646c`（Build 27 = 來源 `046543c` ＋ 分發紀錄 docs）。
- 不做：新 TestFlight build／上傳、解除 DRUM-07E2～K／MUSIC-01M6～M8／M3E HOLD、改音訊引擎、付費 API。
- 受保護路徑 0 diff：`Sources/BeatLabCore/**`、`Sources/BeatLabDSP/**`、`BeatLab/Audio/**`、判分／`PracticeStore`／`ConfigurationStore`／存檔／`lessons.json`、治理框架、既有 PNG 素材。

## 模型路由與派工

| Stage | Tier → 指派 | 檔案權責（互不重疊） |
| --- | --- | --- |
| 08A 盤點 | T1 → `gpt-6-luna` low | `BeatLabUITests/PracticeUITests.swift`（只附加測試）、`docs/design/drum08/08A-inventory.md` |
| 08B 頸部修復 | T3 → `gpt-6.2-sol` xhigh | `BeatLab/Views/DrummerRig.swift`、`BeatLabTests/DrummerRigTests.swift` |
| 08C 設計稿 | T2 → `gpt-6.1-terra` medium（含一輪修正） | `docs/design/drum08/**`（腳本、mockups、08C-design-system.md） |
| 建置、截圖、錄影、整合 | T0（Claude 執行命令） | `docs/slices/DRUM-08.md`、`PLAN.md`、`docs/design/drum08/evidence/` |

Effective model／用量：UNKNOWN（Codex CLI 未回報）。Codex sandbox 無法執行 xcodebuild／模擬器，所有建置與測試由整合者執行。

## 08A 基準取證

- 盤點：`docs/design/drum08/08A-inventory.md`（共用 token、硬編碼樣式計數、版面風險、rig 每幀變換、夥伴 HUD 來源、既有 HOLD、08B/08C 權責）。
- 新 UI 測試（只用既有 accessibility ID，不加產品後門）：`testDRUM08BaselineFivePages`、`testDRUM08BaselineLargestText`、`testDRUM08RecordLessonFourDrumming`（錄影用，第 4 關 65 BPM 連續左右交替約 20 秒）。
- 在 Build 27 原始碼（08A worktree，只加測試）上擷取：`docs/design/drum08/evidence/08A-baseline-build27-contact-sheet.png`。
- 重現（模擬器 iPhone 16 Pro／iOS 27.2）：首頁浮動 Tab 遮住底部內容（大字級更嚴重）；節拍器固定「開始節拍」列遮住拍點卡下緣；遊戲 HUD 顯示「森林樂團 0/4」但四位夥伴已在舞台上。
- 無法取得：未種子資料下首頁第 10 關（fallback 截圖已標示）；第 4 關免解鎖試玩不保存、無正式結算頁（錄影中有試玩結果畫面）。`testDRUM08BaselineLargestText` 第一次通過、第二次失敗（不穩定，未追查）。
- 真機重現：未做（owner 手機未連線）。

## 08B 頸部拉長（Gate A 第一段）

**根因（已由測試與關鍵幀證實）**：`DrummerRig.apply` 每次擊打／每拍的 bounce 讓身體以底部為軸垂直壓縮 5%（頸部接點下降約 2.8 pt），同時把頭往上推 `bounce × 5% × 畫布高`（約 7 pt，140 pt 主角）。兩者相對漂移約 9.8 pt，露出身體圖中頸部那一段，看起來脖子被拉長。判分中 bounce = max(擊打 0～1, 每拍 idle 0.22～0.30)，示範中 max(idle 0.18, 擊打)，所以會隨每一拍反覆伸縮。

**修正**：頭與雙臂跟著身體的壓縮一起下沉（頭以頸部接點跟隨並同比例壓縮），移除向上 head bob。打擊旋轉角、轉軸、Reduce Motion、純函式時間來源不變。整合時補上「肩膀跟著下沉」（Codex 版本只處理頭，肩膀會漂約 2 pt）。

**證據**
- 負例：新的 `testNeckRemainsAlignedAcrossBounceAndStrikes` 在舊 rig 上失敗（14 筆斷言），修正後通過。
- 關鍵幀（SpriteKit 實際渲染、真素材）：`docs/design/drum08/evidence/08B-neck-keyframes-before-after.png`。
- 同條件錄影（同模擬器、同測試、同點擊節奏）：`08B-lesson4-before-build27.mp4`、`08B-lesson4-after.mp4`。
- 回歸：App 單元測試 221 執行、0 失敗、1 skip（關鍵幀渲染測試，需環境變數才跑）；鼓手 rig／示範測試 13/13。
- 未驗證：真機錄影與 60 FPS；自然度須 owner 看影片判斷（不以 AI 自評宣告）。擊打時手臂向兩側水平揮出、夥伴等待／加入語意屬 08H，本輪未改。

## 08C 設計稿（Design Gate，PROPOSED）

- 設計系統提案：`docs/design/drum08/08C-design-system.md`（語意 token→既有 BeatLabStyle／colorset 對應、對比值、亮／暗／沉浸主題、字級、間距、元件、安全區、夥伴狀態映射、待 owner 決定事項）。
- 稿件：`docs/design/drum08/mockups/`（首頁、節拍器、準備、遊戲 0/4・加入中・2/4・4/4・暫停・失誤、結算、375×667 首頁／節拍器、AX5 節拍器、總覽 `contact-sheet.png`），由 `docs/design/drum08/scripts/compose_drum08_gate.py` 以真實素材重現；缺字檢查 PASS。
- 限制：靜態 Pillow 合成稿，畫面精緻度低於實際遊戲；節拍器設定與 AX5 僅摘要；加入動畫、Reduce Motion、VoiceOver、44 pt、十關捲動均未由靜態稿驗證。

## Owner 決定（2026-12-11 第二輪）

- 判定：08A PASS；08B 工程 PASS（自然度與真機待驗收）；08C **Conditional GO**（採用現有方向，不再重畫 13 張稿）。
- 本輪只放行 **08D 共用設計基礎**；08E～08K 分階段放行，新 TestFlight HOLD，DRUM-07／MUSIC-01 暫時 HOLD，UI 穩定後優先恢復關卡與音樂。
- 執行順序：08D → 08E 首頁／08F 節拍器／08H 角色動畫／08G 準備與結算（獨立檔案平行；08I 測試同步）→ 08J 整合與真機 → 回到 DRUM-07／MUSIC-01／08K。
- 指定調整（交給對應 slice，不在 08D 做）：
  - 08H：鼓棒需實際落在鼓面，鼓面回彈與打擊特效同步；不再向兩側水平揮出。
  - 08E：保留清爽版型，加入章節代表角色與森林場景縮圖，增加冒險感；不重做整個首頁。
  - 08G：結算要有森林樂團一起慶祝，4/4 全員加入要有明顯不同的高潮，不只是命中數報表。
  - 全域：工具頁與遊戲頁不強制同背景；統一的是品牌語言與操作體驗。
- 仍待補：08A 真機取證；`testDRUM08BaselineLargestText` 不穩定。
- 本輪停止條件（UI 基礎收斂版）：頭身自然且鼓棒確實敲到鼓面、全 App 視覺與操作統一、夥伴等待／加入／演奏清楚、首頁與節拍器無遮擋、結算有成就感、真機效能與音訊／判分／存檔無退化。達成後停止無明確需求的美術重構。

## 08D 共用設計基礎（結果）

- 路由 T2 → `gpt-6.1-terra` medium；檔案：`BeatLab/Design/BeatLabStyle.swift`、`BeatLab/Design/BLComponents.swift`（新）、`BeatLabTests/DesignFoundationTests.swift`（新）、9 個 colorset 的 light 值、`docs/design/branding/app-style-guide.md`。整合者先登錄專案檔（`9e9dee2`）。
- Token：`BeatLabStyle.Semantic` 語意角色（背景、表面、主次文字、主動作、獎勵、成功、失誤、選取、停用、左右手、舞台背景／表面／文字），對應既有 colorset 與 `ConcertStageTheme`，不複製數值；新增 display／number／caption 字級（Dynamic Type）。
- Colorset light 值套用 08C：canvas #F7F3E3、surface #FFFFFF、accent #245740、muted #405B50、accentSoft #E4EDE5（Home* 同值）；dark 值與舞台色不變（舞台色歸 08H）。
- 元件：`BLScreen`（工具頁骨架，底部保留浮動 Tab 空間）、`.blPinnedActionBar`（以 safeAreaInset 固定底部動作列、不蓋內容）、`BLFeedbackBanner`、`BLLessonRow`（完成／下一關／未解鎖＝圖示＋文字，可放縮圖）、`BLStatChip`／`BLProgressBadge`、`BLStageCard`；全部有 #Preview，舊元件與符號相容。頁面尚未採用（08E～08G）。
- 整合修正：元件總覽測試原本包在 ScrollView 內，`ImageRenderer` 不繪製 ScrollView 內容而輸出空白，改為一般堆疊。
- 證據：`docs/design/drum08/evidence/08D-component-gallery-light-dark-ax5.png`（亮／暗／AX5 實際渲染）。
- 測試：DesignFoundationTests 4/4（語意角色解析、亮暗對比 ≥4.5、colorset 值與 Home 同步、large／AX5 渲染）；App 單元 225 執行、0 失敗、2 skip（環境變數控制的渲染測試）；Interface 2/2、Metronome 3/3、Foundation UI 通過。`testSharedBrandLargestTextSurfacesAndSheets` 在長時間合併執行中失敗一次、Xcode 重試通過，單獨重跑 3/3 通過、Build 27 基線 2/2 通過，記為間歇性。受保護路徑 0 diff。
- 未驗證：浮動 Tab 底部空間是固定 80 pt 估計值，需頁面採用後於短螢幕／真機確認；VoiceOver 實際朗讀。

## 08E～08K（owner「全部做完再上一次架」，2026-12-12）

- 派工：路由皆 T2 → `gpt-6.1-terra` medium；08E／08F／08G／08H／08I 五路獨立 worktree 平行、檔案權責不重疊（整合者先登錄測試檔 `f99a942`），08K 由整合者撰寫。Codex 沙箱無法編譯，所有編譯、測試、截圖、錄影由整合者執行。08H 第一次因 worktree 無治理子模組拒絕執行，補上「路由已由整合者完成」後重派。
- **08E 首頁**：改用 `BLScreen`，首屏可見「今天的冒險／開始冒險」；新增「冒險地圖」三章卡片（章節代表角色＋森林場景縮圖，只用既有素材，未解鎖＝去飽和＋鎖頭＋文字）；冒險足跡加圖例。整合修正：縮圖 `scaledToFill` 溢出區雖被 `clipped()` 隱藏但仍攔截點擊，最大字級時蓋住「開始冒險」→ 裝飾圖 `allowsHitTesting(false)`（`FoundationUITests.testHomepageLargestTextKeepsBothEntryPointsReachable` 由失敗轉通過）。
- **08F 節拍器**：`BLScreen`＋`.blPinnedActionBar`，BPM 卡與拍點卡縮短，「開始節拍」固定列不再蓋住拍點；拍點狀態加「目前」文字。MET-02 功能與識別碼不變，Metronome／Interface UI 測試通過。
- **08G 準備與結算**：準備頁改共用卡片／統計元件並顯示真實關卡、速度、最佳星數與手別提示。結算（整合者補強）：四位夥伴一律顯示，已加入＝彩色＋樂器，未加入＝去飽和虛線框＋「等待中」；4/4 為明顯不同的高潮（「全員大合奏！」大標、夥伴放大並跟拍彈跳、金色光暈，減少動態時靜止）；AX5 改兩欄。儲存／重試／下一場語意不變。
- **08H 舞台角色**：打擊姿勢改為以舞台鼓面位置計算，鼓棒尖端落在對應鼓面（測試容差內），不再向兩側水平揮出；鼓面受擊時壓縮回彈並在接觸瞬間閃光；保留 08B 頸部修正。夥伴定義 waiting→joining→playing→result 映射，未加入者加「等待」標籤、隱藏樂器、維持既有暗色 tint；整合時把 Codex 改的未加入透明度 0.48 改回 0.88（DRUM-06 owner 已否決「幽靈感」）。`DrummerStagePolishTests` 鼓面斷言由固定下移 2.5 pt 更新為壓縮回彈契約。
- **08I 品質負例**：`DRUM08NegativeFixtureTests` 頸部間隙／頭身比、按鈕遮擋矩形、等待態一致性三種檢查器，各有正例與注入負例（偏移 6 pt、重疊矩形、HUD 0 但成員全亮），負例均被偵測。`DRUM08ExperienceUITests` 首頁 CTA（預設與 AX XXXL）不與 Tab 重疊、節拍器控制不與播放列／Tab 重疊，並附首頁、節拍器、第 4 關等待與結算截圖。
- **08K 擴展性**：`DRUM08ScaleFixtureTests` 以離線 lesson JSON 產生 1→10→30 個變體（60/65/70/75 BPM × 4/8 小節 × 5 曲風），全部僅靠資料＋既有 catalog fallback／伴奏／舞台幾何／HUD／結算元件呈現，30/30 接受、不改任何畫面程式；fixture 不進正式課程、不上架。人工工時 `NOT_MEASURED`，不宣稱 300×（報告 `evidence/08K-scale-report.json`）。
- **證據**：`evidence/08G-result-0-2-4-and-ax5.png`、`evidence/08H-strike-frames.png`、`evidence/08H-lesson4-stick-contact.mp4`、`evidence/08J-five-pages.png`、`evidence/08K-scale-report.json`。
- **08J 整合（模擬器部分）**：見下方「狀態」的回歸數字；受保護路徑（Sources、BeatLab/Audio、BeatLab/App、BeatLab/Resources、治理框架）0 diff；Core 59/59。`PracticeUITests` 有 23 個測試在 Build 27 基線同樣失敗（逐一比對，0 個新增失敗），屬既有測試債，本輪未修。
- **未完成／需 owner**：真機錄影與 60 FPS、兒童試玩（GX-05）、VoiceOver 實際朗讀、動畫自然度（須真人看影片）；08K 真機抽驗與人工效率實測。

## 狀態

`08E_08K_DONE_SIMULATOR`：08D～08K 模擬器範圍完成，owner 授權一次上架 TestFlight（結果見下行）；真機／兒童驗收待 owner。DRUM-07／MUSIC-01 HOLD 未解除。
