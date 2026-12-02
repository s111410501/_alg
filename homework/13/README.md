# Lean

> 本文件說明 Lean 的證明觀，並對照本資料夾的 `01_basics.lean`～`04_computability.lean`。
> 讀完你應該能回答兩個問題：
> 1. Lean 到底在證明「什麼東西」？
> 2. 為什麼「編譯器（型別檢查器）不報錯」就等於「證明完成」？

---

## 0. 一句話版本

> **在 Lean 裡，「證明」= 造出一個型別正確的程式。**
> 命題是「型別」，證明是「該型別的一個值」。
> 當 Lean 的核心檢查器（kernel）確認「這個值的型別正確」時，這條定理就算證明完畢。

所以 Lean 不是「幫你想證明」，而是「幫你**驗證**你交出來的證明是否合法」——
就像編譯器不會幫你寫程式，但會檢查你的程式型別對不對。

---

## 1. 核心思想：命題即型別、證明即程式（Curry–Howard 對應）

這是理解 Lean 的關鍵。它把「邏輯」和「程式」看成同一件事的兩面：

| 邏輯世界 | 程式世界（Lean 的型別） | 在 Lean 的寫法 |
| :--- | :--- | :--- |
| 命題 Proposition | 型別 Type | `P : Prop` |
| 證明 Proof | 該型別的值（程式） | `h : P` |
| 「若 P 則 Q」 | 函數型別 | `P → Q` |
| 「P 且 Q」 | 配對型別 | `P ∧ Q`（其實是 `P × Q`） |
| 「P 或 Q」 | 和型別 | `P ∨ Q` |
| 「真」True | 只有唯一值的型別 | `True`，其值為 `trivial` |
| 「假」False | **空型別**（沒有任何值） | `False` |
| 「不存在」 | 空型別 | `¬P` 就是 `P → False` |

兩個直覺：

- 「若 P 則 Q」的證明，就是一個**函數**：你給它一個 `P` 的證明，它回傳一個 `Q` 的證明。
- 「假（False）」沒有任何值，所以只要能造出一個 `False` 的證明，就代表系統矛盾了（爆炸原理）。

本資料夾 `02_proofs.lean` 裡的 `modus_ponens` 就是最好的例子：

```lean
theorem modus_ponens (P Q : Prop) (hp : P) (h : P → Q) : Q := by
  exact h hp      -- h 是函數 P → Q，套用到 hp : P，就得到 Q 的證明
```

注意 `exact h hp`——這根本不是什麼「邏輯魔法」，就是**函數呼叫** `h(hp)`。

---

## 2. 定理就是一個「有型別的常數」

在 Lean 裡，`theorem foo : P := ...` 的意思是：

> 定義一個常數 `foo`，它的**型別是 `P`**，它的**值是某個證明項**。

換句話說，定理名稱本身就是「那個命題的證明」。你可以用 `#check` 看它的型別（＝命題），
用 `#print` 看它的值（＝證明項的長相）。

實際在本機跑出來的結果（`a + b = b + a` 用 `omega` 證）：

```lean
theorem add_comm_demo (a b : Nat) : a + b = b + a := by omega

#print add_comm_demo
-- theorem add_comm_demo : ∀ (a b : Nat), a + b = b + a :=
-- fun a b => Decidable.byContradiction fun a_1 => add_comm_demo._proof_1_1 a b a_1
```

看出來了嗎？**證明項就是一個函數** `fun a b => ...`：給你 `a`、`b`，它回傳「`a+b=b+a` 成立」的證據。
這就是「證明即程式」的具體長相。

而 `#print axioms` 會告訴你這條證明「動用了哪些公理」：

```lean
#print axioms add_comm_demo
-- 'add_comm_demo' depends on axioms: [propext, Quot.sound]
```

對照一個只用 `rfl` 的超簡單定理：

```lean
theorem refl_demo (n : Nat) : n = n := by rfl
#print axioms refl_demo
-- 'refl_demo' does not depend on any axioms
```

`rfl` 那條**完全不依賴任何公理**——因為它只是「定義上相等」的直接反映。
（這也告訴你：Lean 的「證明」有「用到哪些公理」的明確帳本，非常透明。）

---

## 3. 證明其實分三個層次

很多人以為 `by omega`、`by simp` 是「魔法」。其實它們只是三個層次中最外層的**書寫工具**：

```
  ┌─────────────────────────────────────────────┐
  │ ① 表面語法（tactic）：by omega / simp / intro │  ← 你方便寫的
  └───────────────────────┬─────────────────────┘
                          │  tactic 會「生成」證明項
                          ▼
  ┌─────────────────────────────────────────────┐
  │ ② 證明項（term）：真正的 λ 項，如 fun a b => … │  ← Lean 真正儲存的
  └───────────────────────┬─────────────────────┘
                          │  交給核心檢查
                          ▼
  ┌─────────────────────────────────────────────┐
  │ ③ kernel（核心檢查器）：只認極少數推論規則     │  ← 判定合法/非法
  └─────────────────────────────────────────────┘
```

- **tactic 不是證明本身**，它只是「寫一支程式來產生證明項」的輔助工具（Lean 的 tactic 本質上是 meta-programming）。
- **證據是第 ② 層的項**，上面 `#print` 看到的那串 `fun a b => ...` 才是證明。
- **第 ③ 層的 kernel 才是裁判**：它用非常少的規則（變數、函數應用、λ 抽象、歸納型別的建構與遞迴、定義展開），一步步確認「這個項的型別真的是該命題」。

---

## 4. 為什麼「通過 kernel 檢查」就等於「證明完畢」？

這是本文件最想讓你懂的地方。理由有三個：

### (1) 每一步推理都被翻譯成一次型別檢查

數學證明裡的「因為 A，所以 B」通常靠人的直覺補齊。
Lean 不接受任何「顯而易見」的跳步：每個推論都必須是一個合法的型別檢查步驟。
若 kernel 全部通過，代表**從公理與定義出發，用合法的推論規則，真的把該命題推導出來了**。

### (2) 「de Bruijn 準則」：tactic 有 bug 也不影響正確性

即使 `omega`、`simp` 這些 tactic 寫得有 bug，**只要它產生的證明項能通過 kernel，結論就是對的**。
因為 kernel 會獨立地重新檢查那份證明項——tactic 只是「幫你猜證明」的快取，猜錯就會被 kernel 擋下。

所以你可以信任的「根」非常小：

```
   可信基礎 = kernel（幾千行、極少規則）＋ 你用的公理 ＋ 定義
```

複雜的 tactic、龐大的 Mathlib，**全部都要把證明項交給這個小 kernel 過一遍**。這就是為什麼 Lean 的證明值得相信：
不是相信幾十萬行的 tactic，而是相信那個極小、被嚴格審視的核心。

### (3) 這裡的「型別」就是「規格」

一般程式語言裡，型別檢查通過**不代表**程式符合你心裡的需求（`f : Int → Int` 檢查過了，但它可能算錯）。
但 Lean 裡，**你直接把需求寫成命題（型別）**，所以「型別正確」就等於「符合你寫下的規格」。
這正是它比一般測試強的地方：測試只能抽樣幾組，型別檢查是「對所有可能輸入」都成立。

---

## 5. 本資料夾用到的 tactic，各自最後在造什麼證明項？

| tactic | 你寫的 | 它實際在造什麼（概念） | 依賴公理（典型） |
| :--- | :--- | :--- | :--- |
| `rfl` | `2 + 2 = 4` | `Eq.refl`：「定義上相等」的直接證據 | 無 |
| `decide` | `3 < 5` | 把命題化成布林運算，算出 `true` 再用 `rfl` 收尾 | `propext`, `Quot.sound` |
| `simp` | `n + 0 = n` | 套用一連串等式引理做改寫，串成證明 | 視引理而定 |
| `omega` | `a + b = b + a` | 產生一大串算術/反證推理的項（如上面 `byContradiction`） | `propext`, `Quot.sound` |
| `intro` | `P → P` | `fun hp => ...`（λ 抽象） | 無 |
| `apply` | `… : Q` 用 `h : P → Q` | 把 `h` 套用到「待補的 `P` 證明」 | 視情況 |
| `rw [h]` | `a = b → a + a = b + b` | 用 `Eq.rec` 做替換 | 視情況 |
| `induction n` | 證明 `∀ n, …` | 造出 `Nat.rec`（遞迴）的項：基底＋步驟 | 無 |

**重點**：`intro` 對應 λ、`apply` 對應函數應用、`induction` 對應遞迴——
這跟第 1 節的對照表完全吻合。**tactic 名稱只是表面，底層都是同一套「造項」的動作。**

---

## 6. 程式碼詳細介紹

本資料夾共 4 個 `.lean` 檔案，由淺入深：從把 Lean 當一般程式語言，到寫定理證明，再到排序正確性驗證與計算理論示範。

### 6.1 `01_basics.lean` — Lean 4 基礎語法

**定位**：把 Lean 當成「一般程式語言」使用，重點在語法與求值，尚未進入證明。  
**執行方式**：`lean 01_basics.lean`

| 區塊 | 內容 | 關鍵程式 / 指令 | 說明 |
| :--- | :--- | :--- | :--- |
| 1. 基本計算 | `#eval` 求值 | `2 + 3 * 4`、`10 / 3`、`(2 : Int) - 5` | 展示運算優先序、`Nat` 整數除法（無條件捨去）、`Int` 可表示負數 |
| 2. 定義函數 | `def`、`if ... then ... else` | `square : Nat → Nat`、`myAbs : Int → Int` | `square n := n * n`；`myAbs` 用條件判斷處理負數 |
| 3. 模式比對＋遞迴 | pattern matching、total function | `factorial : Nat → Nat`、`fib : Nat → Nat` | `factorial` 用 `0` / `n+1` 分支；`fib` 用 `0` / `1` / `n+2` 分支。Lean 的 `def` 要求覆蓋所有情況，屬總函數 |
| 4. 結構 | `structure`、`deriving Repr` | `Point`（`x, y : Int`）、`Point.plus` | 用具名欄位封裝資料；`⟨1,2⟩` 為匿名建構子寫法；`deriving Repr` 讓 `#eval` 可印出結構值 |
| 5. 歸納型別 | `inductive` | `Color`（`red/green/blue`）、`Color.toChinese` | 自訂有限列舉型別，並以模式比對定義函數；這也是 Lean 做歸納證明的核心機制 |
| 6. 高階函數 | 函數作為參數 | `List.map`、`List.filter`、`List.foldl` | `map` 平方、`filter` 篩偶數、`foldl` 求總和，展示函數式程式風格 |

**重點觀念**：這個檔案的「正確」是「算出預期值」，對應一般程式語言的執行結果；`#eval` 類似互動式的輸出檢查，但還不是形式化證明。

### 6.2 `02_proofs.lean` — 定理證明入門

**定位**：示範 Lean 作為證明助理的核心用法，對應 Curry–Howard：命題是型別、證明是該型別的值。  
**執行方式**：`lean 02_proofs.lean`

| 區塊 | 定理 / 範例 | 使用 tactic / 技巧 | 證明概念 |
| :--- | :--- | :--- | :--- |
| 1. 第一個定理 | `two_add_two : 2 + 2 = 4`、`example : 2 + 2 = 4 := rfl` | `decide`、`rfl` | `decide` 對可判定命題直接計算驗證；`rfl` 用於定義上相等（definitional equality） |
| 2. 命題邏輯 | `modus_ponens`、`modus_ponens'`、`identity` | `exact`、`apply`、`intro` | `P → Q` 是函數型別：`exact h hp` 就是函數應用；`intro` 建立 λ 抽象；`apply` 把目標依函數型別回推 |
| 3. simp 化簡 | `example (n : Nat) : n + 0 = n` | `simp` | 自動套用已知等式引理（如 `Nat.add_zero`）改寫目標 |
| 4. omega 算術 | `a + b = b + a`、`h : a = b ⊢ a + c = b + c` | `omega` | 自動處理線性自然數/整數算術與等式推導 |
| 5. 歸納法 | `double_eq_two_mul`、`my_add_assoc` | `induction`、`simp`、`omega`、`rfl` | `double` 先遞迴定義；`induction n with \| zero \| succ k ih` 產生基底與步驟，`ih` 是歸納假設。`my_add_assoc` 展示手動歸納證明加法結合律 |
| 6. rw 改寫 | `h : a = b ⊢ a + a = b + b` | `rw [h]` | 用既有等式把目標中的子項替換，`rw` 成功改寫後若兩邊相同可自動收尾 |

**重點觀念**：tactic 只是產生證明項的工具；真正被 kernel 檢查的是底層 term。例如 `intro` 對應 `fun ... => ...`、`exact h hp` 對應函數應用、`induction` 對應遞迴子（如 `Nat.rec`）。

### 6.3 `03_lists_sort.lean` — 串列與排序（含正確性證明）

**定位**：前半段實作插入排序並用 `#eval` 驗證範例；後半段用定理證明排序「不改變長度」，說明形式化驗證與一般測試的差異。  
**執行方式**：`lean 03_lists_sort.lean`

| 區塊 | 名稱 | 型別 / 簽名 | 說明 |
| :--- | :--- | :--- | :--- |
| 1. 插入排序 | `insert` | `Nat → List Nat → List Nat` | 將 `x` 插入已排序串列：若 `x ≤ y` 則放前面，否則遞迴插入尾部 |
| 1. 插入排序 | `insertionSort` | `List Nat → List Nat` | 對空串列回傳空；否則先排序尾巴，再把頭元素 `insert` 進去 |
| 1. 範例驗證 | `#eval insertionSort ...` | — | 驗證 `[5,3,8,1,9,2,7]`、空串列、含重複值串列的結果 |
| 2. 長度引理 | `length_insert` | `(insert x xs).length = xs.length + 1` | 對 `xs` 做歸納；`cons` 情況用 `split` 分 `x ≤ y` 與否兩支，分別以 `rfl` 與 `simp [ih]` 收尾 |
| 3. 排序長度不變 | `length_insertionSort` | `(insertionSort xs).length = xs.length` | 對 `xs` 歸納，利用 `length_insert` 改寫，再用歸納假設 `ih` 完成 |
| 4. 額外性質 | `length_reverse` | `xs.reverse.length = xs.length` | 證明 `List.reverse` 不改變長度，作為另一個串列歸納證明範例 |

**重點觀念**：`#eval` 只能檢查少數樣本；`theorem` 一旦通過 kernel，代表對**所有** `List Nat` 輸入都成立。這就是「測試」與「形式化證明」的差別。

### 6.4 `04_computability.lean` — 用 Lean 談「計算」本身

**定位**：呼應計算理論主題，用 Lean 實作 Church 數與二進位加一的圖靈機邏輯，並說明 Lean 總函數限制與停機問題的關係。  
**執行方式**：`lean 04_computability.lean`

| 區塊 | 名稱 | 型別 / 簽名 | 說明 |
| :--- | :--- | :--- | :--- |
| 1. Church 數 | `iterate` | `{α : Type} → (α → α) → Nat → α → α` | 把函數 `f` 套用 `n` 次；`0` 次回傳原值，`n+1` 次先遞迴再多套一次 `f` |
| 1. Church 數 | `Church`、`toChurch`、`fromChurch` | `abbrev Church := (Nat → Nat) → Nat → Nat` | Church 數將自然數表示為「把函數套用 n 次」；`fromChurch` 用 `(+1)` 與 `0` 把 Church 數還原成 `Nat` |
| 1. Church 運算 | `churchAdd`、`churchMul` | `Church → Church → Church` | 加法：`c f (d f x)`，先做 `d` 次再做 `c` 次；乘法：`c (d f)`，把 `d f` 重複 `c` 次 |
| 2. 二進位表示 | `bitsToNat`、`natToBits` | `List Bool → Nat`、`Nat → List Bool` | `List Bool` 表示紙帶位元（`true=1`），最高位在前；`bitsToNat` 用 `foldl` 累積；`natToBits` 用除 2 取餘數後反轉 |
| 2. 圖靈機加一 | `incrBits` | `List Bool → List Bool` | 模擬「二進位加一」：反轉成低位在前後掃描，遇 `0` 變 `1` 停止進位，遇 `1` 變 `0` 繼續進位，全為 `1` 則補一位 |
| 2. 驗證 | `#eval` 測試 | — | 驗證 `1011 + 1 = 1100`、`111 + 1 = 1000`，並對 `0..7` 批次檢查加一結果 |
| 3. 總函數限制 | `loopForever` | `partial def loopForever (n : Nat) : Nat` | 示範不會停機的遞迴；因可能不停機只能宣告 `partial`，且不能用於證明。`#check` 可檢查型別，但不可 `#eval` |

**重點觀念**：Lean 的 `def` 預設要求總函數（保證停機），這讓它能安全地作為證明系統；`partial def` 放寬停機要求，但也失去可作為證明依據的資格，對應停機問題的限制。

---

## 7. 一定要懂的幾條界線（避免誤解「證完＝絕對真理」）

1. **Lean 證明的是「你形式化出來的那個命題」，不是「你心裡想的意思」。**
   如果你把定義寫錯了（例如把排序定義成不是排序），證明再漂亮也沒意義。
   → **形式化的忠實度仍然靠人**，這是整個流程唯一無法自動化的一步。

2. **一致性（consistency）無法在系統內自證**（哥德爾不完備定理）。
   Lean 預設自己的邏輯是一致的；這個「預設」不是 Lean 能證明的。唯一的信任風險是 kernel 本身有 bug。

3. **`sorry` 是假證明。**
   `sorry` 會偷偷塞進一個「我宣稱這是證明」的東西，讓檔案照樣編譯。
   有 `sorry` 的定理其實**沒有被證**。用 `#print axioms foo` 會看到 `sorryAx` 就知道中招了。

4. **額外公理是額外信任。**
   像 `Classical.choice`（選擇公理）、`propext`（命題外延）、`Quot.sound`（商型別）是 Lean 額外採用的公理。
   純 `rfl` 可以做到「零公理」；越用重口味 tactic/引理，依賴的公理可能越多。用 `#print axioms` 隨時查帳。

---

## 8. 一頁速查

| 指令 / 寫法 | 作用 |
| :--- | :--- |
| `#eval e` | 把程式表達式 `e` 算出來並印出（像 `print`） |
| `#check foo` | 顯示 `foo` 的**型別**（＝它證明的命題） |
| `#print foo` | 顯示 `foo` 的**證明項**（真正的 λ 項長相） |
| `#print axioms foo` | 顯示這條證明**用到了哪些公理**（有沒有偷用 `sorryAx`） |
| `theorem foo : P := by …` | 定義一個型別為 `P` 的常數，值是一個證明 |
| `example : P := by …` | 證一個不留名字的命題（只為檢查） |

**三個問題自我檢查你是否真的懂：**

1. 為什麼 `exact h hp`（`h : P → Q`、`hp : P`）可以證明 `Q`？
   → 因為「P → Q」就是函數型別，`h hp` 就是函數應用。
2. 為什麼 `rfl` 能證明 `2 + 2 = 4`？為什麼它不依賴公理？
   → 因為兩邊「定義上算出來」就是同一個值，`Eq.refl` 直接成立，不需要任何公理。
3. 為什麼 tactic 寫錯，證明還是可能正確？
   → 因為最終裁判是 kernel，它會獨立重驗證明項（de Bruijn 準則）。

---

> 本 README 由 opencode 撰寫，內容已用本機 Lean 4.36 實際編譯驗證。
> 建議先讀 `01`～`04` 的程式，再回來看這份說明，會更有感。
