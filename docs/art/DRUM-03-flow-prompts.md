# DRUM-03 美術生成指南（Google Flow + Nano Banana 3）

給 owner 的實作手冊。說明用中文，提示詞（prompt）用英文貼進 Flow。目標：生成一隻「坐著打鼓的恐龍」，拆成 6 個透明 PNG 部件。契約見 `docs/slices/DRUM-03.md`。以下提示詞都還沒實際跑過，結果可能需要微調。

## 0. 準備

在 Flow 把 `BeatLab/Resources/Assets.xcassets/HomeDinosaur.imageset/artwork.png` 上傳成**角色參考圖**，之後每個步驟都帶著它。

## 1. STYLE BLOCK（每個 prompt 都要貼）

依現有 mascot 的觀察整理：扁平向量卡通；圓潤厚實的形狀；中綠色身體；較深綠的圓形斑點；深青色（dark teal）背脊三角形尖刺；奶油色肚子（有淡淡橫向線條）；大而深色的眼睛，帶一個白色高光；**沒有黑色外框線**，形狀靠色塊分界；平塗加柔和的淺色高光／暗部，不是寫實漸層；適合兒童。

```
STYLE: flat vector cartoon illustration of a cute baby dinosaur, rounded chunky shapes, mid-green body (#5FD37A-like) with darker green round spots, dark teal rounded triangle back spikes, cream-colored belly with faint curved lines, big dark eyes with a small white highlight, no black outlines (shapes separated by color only), flat colors with soft simple shading, friendly and kid-friendly, clean edges, high quality. Match the character in the reference image exactly (same colors, same proportions, same style). Make the expression friendly and cheerful, not angry.
```

提醒：參考圖的眉毛有點兇，STYLE BLOCK 最後一句已要求友善表情，若生成仍太兇就在 prompt 加 "soft relaxed eyebrows"。

## 2. Step 1：完整坐姿鼓手

```
[STYLE BLOCK]
The same dinosaur sitting upright on the ground, front three-quarter view facing the viewer, legs forward, tail curled to one side. Both arms raised in a ready pose, each hand holding a wooden drumstick pointing upward and slightly outward. Neutral, friendly face. Do NOT draw drums, floor, shadow, or any props other than the two drumsticks. Fully transparent background. Character centered on a square canvas with generous empty margin on all sides.
```

挑一張最像參考圖、手臂完全分開、沒有被身體遮住的。

## 3. Step 2：拆成部件

方式：把 Step 1 選定的圖當輸入，用編輯（edit）功能，一次產生一個部件。每次都強調「同畫布、同位置」。

**Body**
```
Using this exact image, remove the head and both arms (with drumsticks). Keep only the seated torso, legs and tail, in exactly the same position, size and canvas as the original. Transparent background. Do not move, resize or redraw anything else.
```

**Head（中性）**
```
Using this exact image, keep ONLY the head (including neck-side spikes). Remove the body, arms and sticks. Keep the head at exactly the same position, size and canvas as the original. Transparent background.
```

**ArmLeft**（畫面左邊的手臂；以角色在畫面中的左側為準，兩隻都定好後在檢查表確認方向）
```
Using this exact image, keep ONLY the left arm of the picture, including its wooden drumstick. Remove everything else. Keep it at exactly the same position, size and canvas as the original. Transparent background.
```

**ArmRight**：同上，改成 "right arm of the picture"。

**頭部表情變體**（拿「Head」那張當輸入）

Happy：
```
Using this exact head image, change only the face: eyes closed in happy upward arcs, big open-mouth grin. Keep exactly the same head shape, size, colors, spikes and position on the canvas. Transparent background.
```

Oops：
```
Using this exact head image, change only the face: surprised wide eyes, a small round "o" mouth, one small sweat drop near the temple. Still cute and playful, not sad and not scary. Keep exactly the same head shape, size, colors, spikes and position on the canvas. Transparent background.
```

## 4. 每張圖的檢查表（目視）

- [ ] 背景真的透明（放在棋盤格或深色底上看，不是白底或假棋盤格圖案）
- [ ] 6 張畫布尺寸相同（建議 1024x1024，正方形）
- [ ] 6 張疊在一起（同原點）能拼回完整角色，沒有位移或縮放差
- [ ] 手臂的轉軸位置在肩膀處，手臂根部形狀自然、可繞肩膀轉
- [ ] 沒有烘焙進去的東西：沒有鼓、地板、陰影、其他部件的殘影
- [ ] 沒有文字、浮水印、簽名
- [ ] 與參考圖風格、顏色一致；不像任何現有商業角色
- [ ] Head 三種表情的頭形、大小、位置一致

## 5. 匯出與命名

全部放在同一個資料夾，把完整路徑告訴 Claude。檔名 = 部件 raw value + `.png`，大小寫要完全一致。

| 部件 | 檔名 |
| --- | --- |
| 身體 | `DrumDinoBody.png` |
| 頭（中性） | `DrumDinoHead.png` |
| 頭（開心） | `DrumDinoHeadHappy.png` |
| 頭（俏皮失誤） | `DrumDinoHeadOops.png` |
| 左手臂 | `DrumDinoArmLeft.png` |
| 右手臂 | `DrumDinoArmRight.png` |

Claude 會匯入 `Assets.xcassets`，並調整 `DrummerRigLayout` 的 pivot。少任何一張，遊戲會退回舊 mascot。

## 6. Fallback：圖層拆分失敗時

- 部件對不齊、被改畫：改成**逐個部件單獨生成**，每次都帶同一張參考圖（Step 1 選定的那張），並在 prompt 寫 "same canvas position and size as the reference, only this part, transparent background"。
- 仍然不行：把 Step 1 的完整圖交給 Claude，由 Claude 在本機切出部件（精度取決於圖的分離程度，手臂遮住身體的地方可能需要補畫）。

## 7. 之後

四位森林朋友（三角龍、翼龍、甲龍、長頸龍）要等這隻恐龍被 owner 與孩子判定「明顯比 build 17 好」之後才開始，不要先做。

## 8. 上架前要查

Google 對生成圖片的條款是否允許商用於 App Store 上架；這點尚未查證。
