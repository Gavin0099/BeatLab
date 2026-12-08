# GX-02 — BeatLab 現況與試玩基準確認

> 日期：2026-12-08｜方法：[Game Experience Playbook](../design/GAME-EXPERIENCE-PLAYBOOK.md)｜來源：Issue #5 GX 規劃
> 範圍：只確認現況，不修改 UI、不加功能、不重新設計遊戲。
> 狀態：**BLOCKED_ON_OWNER** — 試玩基準 build 需 owner 選定；其餘檢查依選定版本補做。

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

## 4. 選定後要補的基準檢查（尚未執行）

| 檢查 | 做法 | 狀態 |
| --- | --- | --- |
| 遊戲流程：開始、跟拍、跳躍、結果、重試 | 選定 build 的 UI 流程測試＋手機實際操作一輪 | NOT RUN |
| 觸控 | 手機實際操作 | NOT RUN |
| 音畫是否明顯不同步 | 手機實際觀察；精確量測屬 G1，不在 GX-02 範圍 | NOT RUN |
| 固定試玩條件 | 關卡、BPM、難度、音量、喇叭路徑（建議內建喇叭、不用藍牙） | 待填 |

固定條件草案（選定 build 後確認）：第一個可玩關卡、預設 BPM、Beginner 難度、iPhone 16 Pro 內建喇叭、固定音量、深色／淺色模式擇一並記錄。

## 5. 非宣稱

- 本文件不代表 G1～G4、timing、兒童體驗或發行通過。
- `swift test` 只覆蓋本分支 Core；不代表 build 14／15 的狀態。
- 未修改任何 App 程式、build、規則或試玩內容。
