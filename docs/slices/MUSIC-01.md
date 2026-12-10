# MUSIC-01 — AI Music & Rhythm Design（300× 有效內容生產效率目標）

- **對應 Issue**：[GitHub Issue #7 — MUSIC-01](https://github.com/Gavin0099/BeatLab/issues/7)
- **基準 HEAD**：`product-alpha/drummer-stage` `54c9eef`（保留 `DRUM-04J` 動態分軌音訊架構與 `DRUM-05` Gate 1 成果；與 `DRUM-05` 平行推進、零檔案爭用）。
- **核心原則**：
  - AI 負責音樂風格、原創旋律與編曲結構設計；確定性 Python／Swift 程式負責 MIDI、物理建模音色渲染、分軌、譜面與拍點驗證；人類負責匿名盲聽（`M3`）與兒童實機試玩（`M6`）決策。
  - **300× 為長期可量測挑戰目標，不是已證實達成的宣稱**：合格單位定義為「一份完整可驗收音樂包（原創 MIDI ＋ 5 角色分離 WAV ＋ 0/部分/全員混音 ＋ 同網格節奏譜面 ＋ 授權／SHA-256 manifest ＋ 獨立 Verifier PASS）」，不得以生成數量或放寬門檻灌水。
- **本輪授權範圍**：**僅執行 `M0`、`M1`、`M2A`、`M2B`、`M2C`、`M3`（離線試聽包與獨立驗證），於 `M3` Music Design Gate 停下等待 Owner 盲聽決策**。不修改任何 production Swift／DSP／Core／`lessons.json`／判分／存檔程式，不開啟付費 API 或 Credit Overages。

---

## Slice Map（M0–M8）

| Slice | 工作內容 | 依賴 / Gate | 狀態 |
| --- | --- | --- | --- |
| **MUSIC-01M0** | 現況盤點、效率基準定義、5 角色音訊與譜面介面凍結（`contract.json`） | P0 | **完成** |
| **MUSIC-01M1** | 本機工具、商用授權與 Mac mini M4 16GB 可行性矩陣 | P0 | **完成** |
| **MUSIC-01M2A** | 確定性 MIDI 原創編曲三風格（森林嘉年華、熱帶探險、輕搖滾，60 BPM 4/4，32s / 8 小節＋離線 80/96/112 BPM 參數變體） | M0（平行 Worker A） | **完成（3 套編曲＋12 份標準 MIDI 驗證通過）** |
| **MUSIC-01M2B** | 本機零授權風險物理建模音色引擎（Swift `swiftc -O`：木琴／沙鈴／鈴鼓／Karplus-Strong 烏克麗麗／木質低音基底＋原創打擊與夥伴加入 SFX） | M1（平行 Worker B） | **完成（M4 渲染 32s 5 分軌僅 0.29–0.34s、峰值 RAM ~45 MB＋8 份原創 SFX）** |
| **MUSIC-01M2C** | 節奏教育難度與原創離線譜面三候選（四分、空拍、八分、重音、切分，同 MIDI 時間網格，零改動 `lessons.json`）＋獨立譜面驗證器 | M0（平行 Worker C） | **完成（4/4 譜面 0.000 ms 網格誤差＋負向測試全通過）** |
| **MUSIC-01M3** | **Music Design Gate（強制停下）**：匿名 4 軌同音量（`-18.00 dBFS RMS`）、同 60 BPM、同 32.000s 盲聽包（3 新候選＋既有 `DRUM-04J` 基準）＋單軌／0/部分/4 成員混音＋獨立 Verifier 報告＋密封解答 | M2A/B/C（本輪終點） | **AWAITING_OWNER_M3_BLIND_LISTENING_GATE（停於此處）** |
| **MUSIC-01M4** | 單關五角色完整音樂包與 16 masks 獨立驗證 | M3 GO | **HOLD** |
| **MUSIC-01M5** | 整合至既有 `DrummerBackingTrack` / `DrummerStemMixer`（零改 DSP／Core） | M4 GO | **HOLD** |
| **MUSIC-01M6** | 真機試玩與兒童體驗 Gate | M5 GO | **HOLD** |
| **MUSIC-01M7** | 小批量參數化生成與獨立 Verifier | M6 GO | **HOLD** |
| **MUSIC-01M8** | 1×／10×／30×／100×／300× 階梯效能實測（含人工審核時間） | M7 GO | **HOLD** |

---

## M0 現況盤點與凍結介面

- **既有音訊架構（唯讀重用，零修改）**：
  - `BeatLab/Audio/DrummerBackingTrack.swift`：`DrummerBandStems`（`sampleRate = 48_000 Hz`，`base` ＋ 4 個獨立樂器 `stems[0..3]` ＋ `2s` `codaBase`/`codaStems`，單聲道 Float32，`maxPeak = 0.19` 留出玩家鼓聲餘裕）。
  - 5 角色固定對應：
    - `base`：玩家鼓手空間基底（低音與柔和拍點，避開鼓點中頻撞車）
    - `stem_0`：三角龍 — 木琴／馬林巴（`triceratops_xylophone`）
    - `stem_1`：翼龍 — 沙鈴（`pterodactyl_maracas`）
    - `stem_2`：甲龍 — 鈴鼓（`ankylosaurus_tambourine`）
    - `stem_3`：長頸龍 — 烏克麗麗（`brachiosaurus_ukulele`）
  - 既有基準參考音檔：`art-source/DRUM-04-music/drum04j/06_full_band_4of4.wav`（48 kHz PCM16，16.000s 4 小節 60 BPM，無縫重複 2 次為 32.000s 作為 M3 匿名對照基準）。
- **人工基準誠實標記**：目前尚無人類作曲師於 DAW 手工製作同等 5 角色分軌包之實測人工分鐘紀錄，故 M0 將 `human_manual_baseline_minutes` 誠實標記為 `NOT_MEASURED_YET`；本輪如實記錄自動化 wall time、CPU/RAM 與 Codex token 消耗，**不宣稱任何未量測倍率**。

## M1 工具、授權與 Mac mini M4 16GB 可行性矩陣

| 候選工具 | 本機狀態 | 費用 | 商用／再散布授權 | M4 可行性與判定 |
| --- | --- | --- | --- | --- |
| **Python 3 stdlib MIDI 編譯器 ＋ 原創 Swift (`swiftc -O`) 物理建模音色引擎** | **已內建（Apple M4 arm64）** | `$0` | **100% 原創自有程式碼，零第三方取樣版權風險** | **採用（M2A/M2B/M3 主線）**：原生 ARM64 編譯離線合成 32s 5 分軌僅需 < 0.5 秒、峰值記憶體 < 60 MB，100% 確定性可重現 |
| **macOS 內建 `gs_instruments.dls`（CoreAudio DLS）** | 系統存在（1.99 MB） | `$0` | **未驗證商用再散布錄音權（OS 隨附 Roland GS 音色庫）** | **淘汰（Fail-Closed）**：不得用於可商用 App 音訊輸出 |
| **Python `mido`/`pretty_midi` ＋ `FluidSynth` ＋ MIT SoundFont** | 未安裝 | `$0` | 視所選 SF2 個別授權（如 MIT / CC0）核對 | **備案（未安裝）**：若 M3 盲聽需真實取樣音色，需 Owner 授權安裝並逐檔核驗 SF2 授權 |
| **Stable Audio Open（本機 ML 模型）** | 未安裝（無 PyTorch／權重） | `$0`（門檻內） | Stability AI Community License（需法務確認營收／再散布條款） | **暫緩**：原生精準 60 BPM 無縫分軌分離能力弱，且需數 GB 權重與高 RAM |
| **Suno / AIVA / Lyria（雲端 AI 音樂）** | 未啟用 | 付費訂閱／API | 免費版多禁止商用 | **排除**：違反零付費 API 原則 |

## 檔案權責隔離與保護邊界

- **允許寫入範圍（M0–M3）**：`docs/slices/MUSIC-01.md`、`PLAN.md`（狀態摘要）、`music-pack/MUSIC-01/**`（其中 `m2a_midi/` 專屬 Worker A、`m2b_timbre/` 專屬 Worker B、`m2c_charts/` 專屬 Worker C、`m3_blind_gate/` 由 Orchestrator 彙整驗證）。
- **嚴格禁止修改（0 diff）**：`BeatLab/**`、`Sources/**`、`BeatLabTests/**`、`BeatLabUITests/**`、`BeatLab.xcodeproj/**`、`art-source/DRUM-03/**`、`art-source/DRUM-04I/**`、`art-source/DRUM-05D/**`、`ai-governance-framework/**`、`AGENTS.base.md`。
- **Rollback**：本階段所有產出皆為 `music-pack/MUSIC-01/` 離線檔案與文件，移除該目錄並還原 `PLAN.md` 即可 100% 無副作用回退。

## 本輪實測證據（M0–M3，停於 M3 Music Design Gate）

- **Apple M4 原生渲染實測（`swiftc -O AcousticSynth.swift`）**：
  - `forest_carnival`（230 events）：`0.34 s`、峰值 RSS `47.5 MB`
  - `tropical_adventure`（312 events）：`0.30 s`、峰值 RSS `47.6 MB`
  - `light_rock`（312 events）：`0.29 s`、峰值 RSS `47.6 MB`
  - 8 份原創 SFX 產出：`0.04 s`、峰值 RSS `10.1 MB`
- **獨立音訊與譜面 Verifier 結果（`music-pack/MUSIC-01/m3_blind_gate/m3_verification_report.json`）**：
  - 4 軌匿名盲聽混音（`Track_01.wav`～`Track_04.wav`）：皆為 `48,000 Hz` / 16-bit mono / 精準 `32.000 s`（`1,536,000 frames`），響度精準對齊 **`-18.00 dBFS RMS`**（誤差 `0.00 dB`），峰值 `-3.14 ～ -1.51 dBFS`（全 16 組加入 mask 零爆音），循環邊界 `-120.0 dBFS` 零喀嚓聲。
  - 28 份匿名分軌與漸進混音（每軌含 `0/4 base`、4 單軌、`2/4 partial`、`2s coda`）全數通過非靜音與零削波檢查。
  - `m2c_charts/verify_charts.py`：**4/4 PASS**，`0.000 ms` 網格誤差、最小 IOI `>= 250 ms`、零重疊拍點，且 4 項負向突變測試正確攔截；既有 `lessons.json` 零修改（註：現行 App `lessons.json` 僅支援單一重複小節與 `-` 休止符，M4/M5 整合時須對應轉譯）。
- **誠實非宣稱**：本輪尚未進行人工聽感盲聽、真機播放或兒童試玩，亦尚未量測人類 DAW 基準工時，**不宣稱任何 300× 達成率或音樂好聽度通過**；`M4～M8` 全部維持 **HOLD**。

Status：AWAITING_OWNER_M3_BLIND_LISTENING_GATE（M0–M3 完成，待 Owner 盲聽評分選出音樂方向後再評估 M4–M5）
