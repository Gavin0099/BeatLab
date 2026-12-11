# DRUM-08A 基線與介面盤點

盤點對象：Home、Metronome、Practice preparation、Drummer game、Result，以及共用樣式與恐龍 rig。以下只記錄目前來源；不推論頸部或根因。

## 共用 token 與 colorset

| 類別 | 名稱 | 值／用途 |
|---|---|---|
| BeatLabStyle 顏色 | accent/canvas/surface/ink/muted/line | AccentColor、Canvas、Surface、Ink、MutedInk、Separator；語意角色色 |
| BeatLabStyle 顏色 | accentSoft/onAccent/success/successSoft/reward/rewardSoft | 同名 colorset；柔和底、按鈕前景、成功與獎勵狀態 |
| BeatLabStyle 顏色 | rhythmYellow/rhythmOnYellow | HomeHero；HomeHero 亮底上的固定 Ink 淺色模式解析 |
| BeatLabStyle 尺寸 | maxWidth=680; minimumTarget=44 | 內容最大寬、最小觸控目標（pt） |
| TypeScale | title/action/secondaryAction/body/label | rounded title2 bold/headline bold/headline/subheadline/subheadline semibold |
| Spacing | compact=8, regular=12, content=16, card=20, section=24 | 間距（pt） |
| Radius | card=24, primary=18, control=16 | 圓角（pt） |
| HomeBrand | canvas/surface/ink/muted/forest | 對應 BeatLabStyle；hero=HomeHero；heroInk 固定 RGB 32/62/49 |
| ConcertStageTheme | skyTop=(.05,.09,.16), skyBottom=(.06,.14,.19), surface=(.09,.14,.24), surfaceElevated=(.13,.21,.32) | 夜間舞台底色 |
| ConcertStageTheme | border=金色(.26 opacity), ink=白, muted=白(.74) | 舞台卡片邊框、文字 |
| ConcertStageTheme | leftHand=(.17,.84,.89), rightHand=(1,.53,.25), gold=(1,.86,.38), goldInk=(.12,.11,.22) | 左右手、金色、金色按鈕字 |
| ConcertStageTheme | drumSkin=(.99,.95,.84), shadowInk=(.08,.07,.14) | 鼓面、暗部 |
| Colorset | AccentColor | light RGB .156863/.364706/.270588；dark .647059/.870588/.674510 |
| Colorset | AccentSoft | light .901961/.937255/.894118；dark .160784/.290196/.223529 |
| Colorset | Canvas / HomeCanvas | light .976471/.972549/.933333；dark .070588/.160784/.129412；兩者同值 |
| Colorset | Surface / HomeSurface | light 1/.992157/.960784；dark .113725/.219608/.176471；兩者同值 |
| Colorset | Ink / HomeInk | light .125490/.243137/.192157；dark .929412/.956863/.913725；兩者同值 |
| Colorset | MutedInk / HomeMuted | light .321569/.403922/.356863；dark .725490/.792157/.729412；兩者同值 |
| Colorset | Separator | light .8/.847059/.803922；dark .325490/.427451/.356863 |
| Colorset | OnAccent | light .976471/.972549/.933333；dark .070588/.160784/.129412 |
| Colorset | Success | light .133333/.403922/.274510；dark .560784/.878431/.705882 |
| Colorset | SuccessSoft | light .886275/.949020/.909804；dark .137255/.239216/.196078 |
| Colorset | Reward | light .541176/.298039/.054902；dark 1/.831373/.588235 |
| Colorset | RewardSoft | light 1/.941176/.847059；dark .278431/.215686/.149020 |
| Colorset | HomeForest | light .156863/.364706/.270588；dark .647059/.870588/.674510 |
| Colorset | HomeHero | light 1/.882353/.505882；dark .960784/.811765/.396078 |

所有 colorset 均為 sRGB、不透明，並有 universal light 與 dark appearance。來源：`BeatLab/Design/BeatLabStyle.swift`、`BeatLab/Resources/Assets.xcassets/*.colorset/Contents.json`。

## 頁面外硬編碼樣式盤點

計數規則：在列出的 View 檔逐行計算至少符合一項的行：`Color(red:)`、`UIColor(red:)`、`.font(.system(size:)`、數字型 `.padding`、數字型 `cornerRadius:`。重複符合的同一行只計一次；含動態 `cornerRadius` 的行不計。SpriteKit `DrummerRhythmScene` 獨立列出，不混入 SwiftUI 頁面統計。

| 頁面族／檔案 | 命中行數 | 代表例 |
|---|---:|---|
| Home — `BeatLab/Views/HomeView.swift` | 15 | `HomeView.swift:28` padding 20/12/48；`:146-147` 固定字級；`:104-105` corner 28 |
| Metronome — `BeatLab/Views/MetronomeView.swift` | 5 | `MetronomeView.swift:146-153` 固定 transport padding 20/12；tempo `.system(size:)` 由 ScaledMetric 提供 |
| Preparation/journey — `BeatLab/Views/PracticeView.swift` | 74 | `PracticeView.swift:64-68` preparation padding 20/corner 20；`:114-119` safe area inset；此檔也含 journey、runner、result helper |
| Drummer game — `BeatLab/Views/PracticeComparisonView.swift` | 14 | `PracticeComparisonView.swift:63-65` 舞台 padding；`:135-147` pad clip/corner |
| Drummer game — `BeatLab/Views/DrummerStageView.swift` | 9 | `DrummerStageView.swift:75-88` HUD 與 stage bottom padding；`:109-115` demo control padding |
| Drummer game SpriteKit — `BeatLab/Views/DrummerRhythmScene.swift` | 15 | `DrummerRhythmScene.swift:69-76` UIColor 舞台色；`:95` note outline 顏色；`:298` miss 顏色 |
| Result — `BeatLab/Views/GameResultView.swift` | 9 | `GameResultView.swift:44-61` 團員卡片 padding/corner；`:98-99` stats 卡片 corner |

較大或重複的頁面數值例：Home journey panel 使用 20、24、28 pt 等局部值（`HomeView.swift:28, 100, 104-105, 188-189`）；Practice 檔涵蓋多個頁面族，74 行命中不能解讀為 preparation 單頁數量；遊戲場景 SwiftUI 規則與 SpriteKit 座標採各自固定值。此表是來源行盤點，不代表每個數值均需 token 化。

## 版面與捲動風險位置

| 情況 | 來源與位置 | 觀察事實 |
|---|---|---|
| Home 捲動及底部空間 | `HomeView.swift:17-30` | 主畫面為 ScrollView，內容底 padding 48；TabView 的系統 tab bar 浮於內容上方 |
| Tab bar 顯示 | `RootView.swift:14-33` | 三個 tab 放在 TabView；Practice 活動時隱藏 tab bar（`:31`） |
| Metronome 固定開始列 | `MetronomeView.swift:21,146-155` | ScrollView 外層 `safeAreaInset(edge:.bottom)` 放 transportButton，內容需在其上方捲動 |
| Practice 固定底列 | `PracticeView.swift:38-86,114-120` | ScrollViewReader 包 ScrollView；一般 drummer 不放底列，校準且非 XXXL 時 inset 顯示 tap panel |
| 結果捲動餘量 | `PracticeView.swift:85-86` | finished 狀態內容底 padding 80 |
| Practice 頁 navigation/tab bar | `RootView.swift:31`; `PracticeView.swift:127-129` | active 非校準時隱藏 navigation bar；活動時另隱藏 tab bar |

## 恐龍 rig 與每幀姿勢欄位

| 節點/變換 | 初始配置 | 每次 `apply` | 來源 |
|---|---|---|---|
| body | sprite anchor `(0.50,0.10)`；position 依 anchor、z=0 | 僅 `yScale = 1 - 0.05*bounce`；未每幀改 position 或 rotation | `DrummerRig.swift:28-36,52-64,85-95` |
| head variants | anchor `(0.504,0.497)`；position 依 anchor、z=1 | 三個 head 的 `position.y` 加 `bounce*canvasHeight*0.05`；依 mood 切換 isHidden；未改 scale/rotation | `DrummerRig.swift:30,65-67,91-95` |
| left arm | anchor `(0.396,0.413)`；z=4 | `zRotation = 1.10 * clamp(leftStrike)`；未改 position/scale | `DrummerRig.swift:31,68,88` |
| right arm | anchor `(0.622,0.413)`；z=4 | `zRotation = -1.10 * clamp(rightStrike)`；未改 position/scale | `DrummerRig.swift:32,69,89` |
| Reduce Motion | — | bounce 歸零、兩臂 rotation 歸零；head 回到基準 y，mood 可切換 | `DrummerRig.swift:85-95` |
| rig input (demo) | — | `updateDemo` 從 demo stroke/step phase 算 demoMotion、idleBounce，向 apply 傳 left/right strike、bounce；`DrummerRhythmScene.swift:698-771` |
| rig input (judged) | — | `update` 從實際 matched hand/strikeAge 得 motion、miss age 決定 mood；bounce 為 strikeBounce 與 idleBounce 較大值；`DrummerRhythmScene.swift:525-563` |

不推論頸部或任何根因。此 rig 對 body 使用 yScale、head 使用 y position、arms 使用 rotation；每幀未直接變更 head/body/arms 的 x position。

## ForestBandMemberRig 與夥伴畫面狀態

| 情況 | 每幀更新欄位 | 來源 |
|---|---|---|
| 未加入 | bodyGroup position y=`canvasSize*bodyBob*.35*beatPulse`；zRotation=`bodySway*.45*beatWave`；scale=`1+.015*beatPulse`；instrument rotation=0 | `ForestBandMemberRig.swift:198-224` |
| 已加入 | bodyGroup position y=`canvasSize*bodyBob*beatPulse + canvasSize*.10*pop`；zRotation=`bodySway*beatWave`；scale=`1+.28*pop+.04*beatPulse`；instrument rotation 按成員 swing/phase 分別計算 | `ForestBandMemberRig.swift:225-238` |
| Reduce Motion | bodyGroup position zero、rotation 0、scale 1；instrument rotation 0 | `ForestBandMemberRig.swift:209-214` |
| base/happy 視覺 | joined 且 happy 或 entrance>0 時切換 happy/base；未加入 sprite tint blend .22，加入時 0 | `ForestBandMemberRig.swift:201-208` |
| 舞台加入狀態 | joined member 亮度/位置、加入 leap、halo/beam/pad/note 顯示由 joinedMask 與 energy/時間更新；加入提示 label 最長顯示 1.8s | `DrummerRhythmScene.swift:585-695` |

結果 UI 的「森林樂團 n/4」由 `GameResultView` 根據 joined bars 數量呈現；團員 joined 使用 happy 資產、全彩與金色外框，未 joined 降飽和/透明（`GameResultView.swift:36-90,155-185`）。遊戲 HUD 的同文案由 `DrummerHUD.collectionLabel(joinedCount:)` 產生；badge、progress dots 與 friend cue 由 `DrummerStageView.swift:135-220` 呈現。遊戲中的四位團員使用 `ForestBandMemberRig` 的 base/happy/instrument 圖片及舞台節點視覺（`DrummerRhythmScene.swift:173-213,634-695`）。`DrummerConcertProgress.friends` 提供成員顯示名稱（`BeatLab/App/DrummerConcertProgress.swift`）。

## DRUM-08 不可解除的既有 QA/HOLD

| 狀態 | 依據 | 不可宣稱／解除 |
|---|---|---|
| G1/G2/G3/G4 未接受 | repo owner direction（AGENTS.md）及 PLAN 中相關 gate | 不因 08A baseline capture 而標 VERIFIED/DONE 或 release-ready |
| DRUM-07 E1–K HOLD | `docs/slices/DRUM-07.md:55-59` | 十關正式 UI 切換、後續 DRUM-07 slices、TestFlight Build 27 上傳仍 HOLD |
| MUSIC-01 M4–M8 HOLD | `docs/slices/MUSIC-01.md:22-25,70` | 多角色完整音樂包、整合、真機/兒童 gate、參數生成與階梯效能仍 HOLD；不可宣稱盲聽/真機/兒童或 300× 已通過 |
| iOS/macOS/device acceptance 未有本任務證據 | repo 規則：此環境不可執行 Xcode/simulator | 本次未執行 build、XCTest、模擬器、真機或兒童測試；來源盤點不是 QA pass |

## DRUM-08 分片 ownership 建議

| Slice | 精確檔案所有權 | 邊界 |
|---|---|---|
| 08B rig fix | `BeatLab/Views/DrummerRig.swift`；若確有必要，僅同步修改 `BeatLabTests/DrummerRigTests.swift` | rig layout/apply 與其單元測試；不改 scene 的節奏/計分、遊戲流程、資產或 shared design tokens |
| 08C design mockups | 新增 `docs/design/drum08/08C-mockups.md` 與獨立 mockup 圖檔（同目錄） | 僅視覺稿/註記；不寫 Swift、資產目錄、Xcode project 或 rig。若需把 mockup 落地，另立獲授權實作 slice |
