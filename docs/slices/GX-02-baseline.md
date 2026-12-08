# GX-02 — BeatLab 現況與試玩基準確認

> 日期：2026-12-08｜方法：[Game Experience Playbook](../design/GAME-EXPERIENCE-PLAYBOOK.md)｜來源：Issue #5 GX 規劃
> 範圍：只確認現況，不修改 UI、不加功能、不重新設計遊戲。
> 狀態：**DONE — 可進行探索性試玩** — 2026-12-09 owner 選定 A（build 15 鼓手），自動基準完成，owner 手機實際操作一輪回報正常。

## 1. 已確認事實

| 項目 | 結果 | 證據 |
| --- | --- | --- |
| 本分支（`codex/bl-001-app-foundation`）版本 | 0.1.0（10），即 TestFlight 10 來源；10-05 後只有 CI／治理 commits，App 來源未變 | `project.pbxproj`、git log |
| owner iPhone 16 Pro 已安裝版本 | **0.1.0（14）**（`com.gavin0099.beatlab`） | `xcrun devicectl device info apps`（唯讀查詢） |
| build 14 來源 | `origin/product-alpha/ui-checkpoint`（最後 commit c83b504，2026-10-17），比本分支多 109 commits、App／Core 58 檔變更；含 TF10 commit，未合回本分支 | `git log`、`git diff --stat` |
| build 14 的 owner 判斷 | 該分支紀錄 owner 已拒絕 build 14 視覺（cd7872b，UI-STAGE-02） | product-alpha `PLAN.md`、`docs/slices/UI-STAGE-02.md` |
| 更新的候選 | 同分支準備了 build 15「鼓手」試玩候選（第三課恐龍鼓手），紀錄為已簽署、待安裝 | 5f5c2d2、c83b504 |
| 本分支 Core 自動測試 | `swift test`：50 XCTest、0 failures | 本機 Xcode 27.2，2026-12-08 |
| G1～G4、BL-002A | 皆未接受（PLAN：物理 timing、兒童體驗、完整 accessibility 未驗收） | `PLAN.md`、`docs/mac-acceptance.md` |
| CI | repo 的 GitHub Actions 為停用（`enabled:false`），hosted macOS 亦暫停；沒有 CI 證據 | `gh api .../actions/permissions` |

## 2. 對 GX-03 的影響

- 手機上的版本與本分支不是同一條產品線，試玩前必須先選定基準，否則觀察結果無法對應到要修改的程式。
- build 14 的視覺已被 owner 拒絕；拿它做試玩，可能把已知不接受的畫面問題混進體驗觀察。
- Playbook §3：若出現明顯 timing／輸入延遲，先回工程軌。G1（真機 timing）未驗收，試玩紀錄需註明此限制，不能把節拍感受問題直接當成玩法問題。

## 3. 待 owner 決定

選定試玩基準（擇一）：

| 選項 | 內容 | 代價 |
| --- | --- | --- |
| A | product-alpha build 15 鼓手候選（最新玩法） | 需安裝到手機；需確認該分支是否為後續主線 |
| B | 手機現有 build 14 | 免安裝；但視覺已被拒絕 |
| C | 本分支 build 10（TestFlight 10） | 與治理更新同分支；但落後 109 commits 的玩法變更 |

## 4. 選定基準：A — build 15 鼓手（2026-12-09）

### 4.1 建置與安裝（AI 完成）

| 項目 | 結果 |
| --- | --- |
| 來源 | `origin/product-alpha/ui-checkpoint` c83b504；App／Core／project 與鼓手 commit cc6f5e7 無差異 |
| 原 PHONE-11 簽署包 | 本機已不存在，依原配方重建（不是原包恢復） |
| 建置 | Debug iphoneos，`com.gavin0099.beatlab`，team P358EB3X9H，只以 command override `CURRENT_PROJECT_VERSION=15`；BUILD SUCCEEDED |
| 簽署 | `codesign --verify --deep --strict` PASS；development profile 到期 2027-10-22，含 owner iPhone UDID |
| 安裝 | `devicectl` 原地更新，手機顯示 0.1.0（15）；同 bundle，保留既有進度資料 |
| 啟動 | `devicectl process launch` 成功；畫面與操作未由 AI 觀察 |

### 4.2 自動檢查（build 15 來源）

| 檢查 | 結果 |
| --- | --- |
| `swift test`（Core） | 59 tests，0 failures |
| App tests（iOS 27.2 simulator，iPhone 17） | 130 tests，0 failures |
| UI：啟動與首頁／節拍器／練習導覽 | PASS |
| UI：鼓手實際輸入、暫停、重試、零分結果與不寫入進度 | PASS |
| UI：鼓手最大字級控制 | **FAIL，重跑仍 FAIL**：暫停後「繼續」按鈕在畫面範圍內但不可點（`isHittable=false`，疑被遮擋）。屬最大字級 accessibility 問題；預設字級試玩不受影響。依 GX-02 範圍不修改，列入後續工程追蹤 |
| BeatLab validators（timing authority／scope boundary） | 皆 PASS（35 Swift／36 檔；BeatVisualizer `TimelineView` 為展示用警告） |

### 4.3 owner 手機檢查

| 檢查 | 怎麼看 | 狀態 |
| --- | --- | --- |
| 版本 | 設定或關於頁確認 0.1.0（15）（`devicectl` 已確認安裝版本） | 已由工具確認 |
| 遊戲流程 | 練習 → 練習設定 → 第三課八分音符「恐龍鼓手」試玩 → 開始、跟拍、結果、重試 | owner 回報正常（2026-12-09，口頭回報，無錄影） |
| 觸控 | 左右鼓墊點擊有反應 | owner 回報正常（2026-12-09，口頭回報，無錄影） |
| 音畫明顯不同步 | 只看是否「明顯」對不上；精確量測屬 G1 | owner 回報正常（2026-12-09，口頭回報，無錄影） |

### 4.4 固定試玩條件（GX-03 用）

- Build：0.1.0（15），product-alpha c83b504。
- 入口：練習 → 練習設定 → `comparison.eighth.drummer`（第三課八分音符鼓手試玩）。
- 難度與速度：試玩入口預設值，不調整。
- 裝置：owner iPhone 16 Pro，內建喇叭（不用藍牙），固定中等音量，預設字級。
- 記錄：每位測試者開始前確認以上條件一致。

### 4.5 GX-02 結論

現有 build 15 足以進行 GX-03 探索性試玩。已知限制：G1 真機 timing 未驗收（試玩紀錄須註明）；最大字級「繼續」按鈕不可點（試玩用預設字級）。

## 5. 非宣稱

- 本文件不代表 G1～G4、timing、兒童體驗或發行通過。
- simulator 測試不代表真機 timing、音畫同步或兒童體驗；最大字級失敗未修正。
- 未修改任何 App 程式、build、規則或試玩內容。
