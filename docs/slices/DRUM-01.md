# DRUM-01 — 恐龍鼓手關卡：可玩品質打磨

> 日期：2026-12-09｜分支：`product-alpha/drummer-stage`｜方法：[Game Experience Playbook](../design/GAME-EXPERIENCE-PLAYBOOK.md)
> 來源：owner 2026-12-09 指示「完成一個真正好玩、具有完整視覺與打擊回饋的恐龍鼓手關卡，並安裝到手機讓你試玩」；build 14 已被 owner 評為粗糙。

## 目標與體驗假設

目標玩家：學節奏的孩子；入口：練習 → 練習設定 → 第三課八分音符恐龍鼓手（32 拍、約 20 秒）。

基準（build 15 截圖觀察）：兩條淡色軌道佔滿畫面且大多空白；音符是扁平黃色長條；恐龍縮在左上角，和玩家敲的鼓面分離；命中只有小字「Perfect」；點擊聲極短極小（40 ms 低頻），沒有震動。

假設：把畫面變成一個「舞台」、讓每一下敲擊都有看得到、聽得到、摸得到的回應，孩子會更清楚「音符到鼓面就敲」，也更想再玩一次。這是待 owner 試玩確認的假設，不是已證實結論。

## 範圍

風險 L1（presentation／input feedback）。不改時序、判定、評分、保存。

Allowed：
- `BeatLab/Views/DrummerRhythmScene.swift`：舞台、軌道、音符、鼓、恐龍、命中火花、判定字、連擊、漏拍提示的視覺重做。
- `BeatLab/Views/DrummerStageView.swift`：判定提示樣式、觸覺回饋（沿用使用者的「震動」設定）。
- `BeatLab/Audio/MetronomeAudio.swift`：`PracticeFeedbackVoice` 新增只供鼓手關使用的左／右鼓聲 buffer 與播放入口；沿用同一個 player node、`.interrupts` 取代、不排程、不碰 render kernel。
- `BeatLab/App/PracticeStore.swift`：`tap` 在 `presentation == .drummer` 時改播鼓聲（同一個時間點、同一個 `feedbackAudio`）。
- `BeatLabTests/`：新增鼓聲 buffer 與場景測試。
- 本文件、PLAN、驗證紀錄。

Forbidden：`Sources/BeatLabCore/**`（matching、target、scoring、lesson JSON）、render kernel／transport／scheduler、既有 `makeBuffer`（其他關卡點擊聲不變）、其他九關畫面、進度保存、權限、新第三方套件。

## 不變條件

- 場景每一幀只從邏輯音訊時間與實際 matcher 結果取樣；任何節點、動畫、粒子都不能產生命中或聲音。暫停時畫面凍結。
- 現有測試鎖定的座標與節點名稱保留：`note.N`（場景直屬子節點）、`stick.left/right`、`strike.left/right`、`drummer`、`drum.left/right`、`hitY = 66`、軌道 x = 寬度 25%／75%。
- 鼓聲對所有判定相同（不以聲音洩漏判定），左右只差音高；長度 ≤ 0.12 s、峰值 ≤ 0.35、頭尾為 0、單聲道。
- Reduce Motion：不晃動、不飛散粒子，只保留靜態亮起。

## 驗證計畫

1. 既有 drummer 單元測試與 UI 測試全部 PASS（座標、反彈、暫停凍結、零輸入、最大字級既有問題另記）。
2. 新增：鼓聲 buffer 形狀測試（長度、峰值、左右不同、所有判定相同）；場景火花／判定字只由實際命中驅動、暫停凍結。
3. Core `swift test`、App tests PASS；validators PASS（Audio 目錄不得出現 UI timer）。
4. simulator 截圖目視檢查（亮／暗）；signed build 16 安裝 owner iPhone。
5. owner 手機試玩判斷 GO／FIX／STOP。

失敗路徑：鼓聲在真機延遲或爆音 → 退回舊 feedback 聲音（保留視覺）；視覺效能掉幀 → 減少粒子數。

## Rollback

revert 本 slice commits；不涉及資料或 schema。

## 實作結果（2026-12-09）

- 舞台：夜間舞台漸層、星點、兩道聚光、舞台地板；恐龍置中、前方雙鼓與木質鼓棒。
- 左右分色：左青、右橘，貫穿軌道、音符、鼓身與恐龍面前的鼓。
- 音符改為鼓面造型；最後 1/4 行程出現收縮的接近圈。
- 命中：鼓面亮白下沉、外圈擴散、8 顆火花（Perfect 金色）、車道上方彈出判定字（含陰影）、Perfect 時舞台輕晃。
- 連擊：連續 Perfect ≥ 2 顯示中央大數字。漏拍：該車道顯示「漏了」並淡出。
- 聲音：鼓手關改播左右兩種鼓聲（110 ms、峰值 ≤ 0.35、所有判定同聲）；其他關卡點擊聲不變。
- 觸覺：依「震動」設定，命中時 medium impact（Perfect 較強）。
- 中央提示文字只保留「先聽／漏拍／到鼓面就敲」等引導；判定改由車道顯示，VoiceOver 仍讀完整提示。

## 驗證

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 59 PASS |
| App tests（iOS 27.2 sim） | 134 PASS（含新增 4：鼓聲 buffer、離線 graph、特效只由實際命中驅動與暫停凍結、Extra／Reduce Motion） |
| UI：鼓手實際輸入／暫停／重試／零分 | PASS（修正前後各一次） |
| UI：鼓手最大字級 | FAIL（既有問題：暫停後「繼續」不可點；不在本 slice 範圍，未修） |
| BeatLab validators | PASS |
| 截圖目視 | 改前後對照見本機 xcresult；判定字重疊已修 |
| signed build 16 | Debug iphoneos、只 override build 號；codesign PASS；已原地安裝並啟動 owner iPhone |
| 真機 timing／延遲、兒童體驗 | NOT RUN |

## 狀態

IMPLEMENTED_INSTALLED_WAITING_OWNER_PLAYTEST — 等 owner 手機試玩判斷 GO／FIX／STOP；GO 後才推到其他九關。
