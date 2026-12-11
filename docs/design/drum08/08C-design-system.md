# DRUM-08C 森林音樂冒險 — PROPOSED

**全部內容為提案，等待 owner GO；不是已接受的設計或實作規格。** 此稿使用 UI-BRAND-01 的同一組語意角色與元件，提議調整部分 light 值及擴充舞台角色，並非新增第二套設計系統。現行權威仍為 `BeatLab/Design/BeatLabStyle.swift`、colorset 和 `docs/design/branding/app-style-guide.md`。PNG 是靜態設計證據，不是 App 截圖；數字、進度、樂團成員和成績均為示例資料。

## 語意色票（PROPOSED）

| 語意名稱 | 提案 hex | 既有映射／擴充 | 用途 |
|---|---|---|---|
| canvas | #F7F3E3 | BeatLabStyle.canvas / Canvas，提案替換 light #F9F8EE | 工具頁畫布 |
| surface | #FFFFFF | BeatLabStyle.surface / Surface，提案替換 light #FFFDF5 | 卡片、工具列 |
| ink / night | #142D39 | BeatLabStyle.ink；延伸 ConcertStageTheme.skyBottom | 主要文字、舞台深色底 |
| green | #245740 | BeatLabStyle.accent / AccentColor，提案替換 light #285D45 | 主要動作、標題、選取 |
| muted | #405B50 | BeatLabStyle.muted / MutedInk，提案替換 light #52675B | 次要文字 |
| soft | #E4EDE5 | BeatLabStyle.accentSoft / AccentSoft，light 延伸 | 次按鈕、選取底 |
| gold | #F5CF76 | BeatLabStyle.reward、HomeHero 與 ConcertStageTheme.gold 的提案延伸 | 舞台強調、結果主動作 |
| left | #36B8BE | ConcertStageTheme.leftHand 提案調整 | 左手軌道，搭配「左 L」 |
| right | #EF984F | ConcertStageTheme.rightHand 提案調整 | 右手軌道，搭配「右 R」 |

## 文字對比（PROPOSED）

腳本依 WCAG 相對亮度公式計算不透明 sRGB 色對；以下列出稿中使用的純色文字／底色組合。全部至少 5.98:1，超過一般文字 AA 4.5:1；這不涵蓋字體邊緣反鋸齒、圖片、動態透明疊層、系統材質或原生呈現。

| 前景 / 背景 | 比率 |
|---|---:|
| ink / canvas | 12.90:1 |
| ink / surface | 14.34:1 |
| green / surface | 8.36:1 |
| green / canvas | 7.52:1 |
| muted / canvas | 6.67:1 |
| muted / surface | 7.42:1 |
| surface / green | 8.36:1 |
| night / gold | 9.61:1 |
| surface / night | 14.34:1 |
| gold / night | 9.61:1 |
| night / teal | 5.98:1 |
| night / orange | 6.33:1 |
| green / soft | 6.98:1 |
| ink / soft | 11.98:1 |

## 佈景與型態（PROPOSED）

- Light 工具頁：canvas／surface／ink／green，森林只作小型角色與語意提示；不將森林背景鋪滿每頁。
- Dark 工具頁：沿用現有 colorset 的 dark 值與 BeatLabStyle 動態解析；尚無本提案 dark 畫面或實測，不把上述 light 比率當 dark 證據。
- Immersive：ConcertStageTheme 與現有樹屋素材；HUD、訊息使用不透明 night 底，左／右使用顏色加文字和位置。提案色是否取代現有舞台色仍待確認。
- TypeScale 延續現有 rounded title2、headline、subheadline 及 Dynamic Type；圖稿近似標題 20–25 pt、內文 13–16 pt、BPM 48 pt，並非將這些數字固定到 SwiftUI。AX5 圖為大字排版示意，不是系統 Dynamic Type 的實際截圖。
- 延用 Spacing 8／12／16／20／24 pt；Radius card 24、primary 18、control 16 pt。元件交互區至少 44×44 pt，實際 frame 與可點區需原生驗證。

## 元件與互動契約（PROPOSED）

- CTA：主要操作實心 green、白字；次要操作 soft、green 字；明確文字及圖示，停用時文字說明與 accessibility trait 均要存在。
- Card：surface 與 24 pt 圓角；首頁將下一關、速度及直接開始放在一起，已完成／未解鎖均有文字。
- Toolbar：標題與返回／復原／重做有獨立可觸控區；節拍器速度、當前拍及開始／停止同時可見。
- Tab：首頁、節拍器、練習，順序遵循 RootView；選取底形狀加文字與 selected trait。浮動列不擋內容。
- Sheet：沿用現有元件及主／次動作、關閉或返回與 VoiceOver 焦點；本組未繪製獨立 sheet。
- Feedback：命中與 miss 應有可讀文字、形狀與動態／可選回饋，不能只靠色彩；miss 示意以「沒跟上，再試一次」表達。
- HUD：固定顯示「森林樂團 n/4」，計數僅反映實際加入；0、2、4 的例子對應可見成員。結果只列實際加入成員及真實運算成績，圖中 26/32 與 2/4 是示例。

## 安全區與捲動（PROPOSED）

狀態列與 Dynamic Island 保留頂部空間，底部保留 home indicator；畫面浮動 Tab 之上設 scroll content inset，至少包含 Tab 高度、底部安全區與 16 pt 緩衝。首頁十關都應可捲到 Tab 上緣以上，短版圖示意已捲至後段；節拍器其餘設定可捲動，BPM／拍數／transport 須維持同時可見。這些是實作要求，靜態圖不證明可捲性或實際命中範圍。

## 夥伴狀態（PROPOSED）

- 等待：舞台邊／灌木後只探頭，加「等待」標示；不持樂器參與，HUD 不計入。
- 加入中：從邊緣走入，獨立「加入中」提示；確認正式加入前計數不增加。Reduce Motion 用直接出現與文字替代移動。
- 演奏中：站上舞台、持樂器／有演奏姿態，計入 HUD。
- 結果：只顯示本次實際加入者與數量，不以預設滿員代替。

## 不變與待 owner 決定（PROPOSED）

保留既有課程及控制項、B+ 樹屋與雙透視軌道、節拍器／練習功能，不新增貨幣、商店、帳號或外部服務；此交付不修改 App 或素材。待決：提案色是否覆蓋現有 token、dark 如何對應、成員加入與計數時點、遊戲／結果視覺的接受程度、大字與短螢幕的固定 transport 取捨，以及 sheet 的具體布局。

目前稿件限制：加入中為單張靜態示意，尚未驗證動態路徑、加入時點或 Reduce Motion；等待角色以縮小、去色與既有前景樹叢遮擋表達，素材本身可能包含樂器，仍需確認等待姿態。鼓手以同畫布原點組合既有身體、頭及雙臂並加入鼓具，但舞台站位與遮擋仍待視覺審閱。軌道參考現存 B+ 圖稿，並非原生遊戲截圖；此工作樹的 TestResults 截圖不可用。節拍器設定與 AX5 僅顯示可捲動項目摘要，未逐項展示完整控制；靜態稿無法驗證 44 pt、十關可達、VoiceOver、真實資料、暗色、裝置或兒童可用性。Home 範例進度與結果並非持久化資料。待補上述證據後再請 owner 審閱，不能視為 GO。
