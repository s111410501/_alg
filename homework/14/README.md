# Homework 14：用 Lean 重做 Lambda Calculus

本資料夾把作業 06（Python 版 λ-演算解譯器）用 **Lean 4** 重做一次。
核心檔案只有一個：

```
lambda_calculus.lean
```

在終端機執行：

```bash
lean lambda_calculus.lean
```

> 若終端機顯示中文亂碼，先把主控台編碼設成 UTF-8：
> `[Console]::OutputEncoding = [Text.UTF8Encoding]::new()`（PowerShell）。

---

## 1. 這個檔案做了什麼？

| 區塊 | 內容 | 對應的 Lean 定義 |
| :--- | :--- | :--- |
| 1 | λ-項的抽象語法樹 | `inductive Term`（`var` / `abs` / `app`） |
| 2 | 自由變數、避免捕獲的代入 | `freeVars`、`substWith`、`subst` |
| 3 | 美觀列印 | `pretty`、`ToString Term` |
| 4 | β-歸約（正規序）與逐步追蹤 | `step`、`normalize`、`trace` |
| 5 | 有名稱的巨集定義 | `defs` 環境、`expand` |
| 6 | Church 數還原成 `Nat` | `countVar`、`churchToNat` |
| 7 | 測試與追蹤輸出 | `runTrace`、`#eval` |
| 8 | 用 kernel 驗證（不只抽樣） | `example ... := by decide` |

和 Python 版最大的差別：**不需要手寫 parser**。
Lean 的歸納型別 `Term` 本身就是語法樹，用 `lam`、`ap`、`v` 直接建構即可；
錯誤的 λ-項在語法層就打不出來。

---

## 2. 抽象語法樹（AST）

```lean
inductive Term where
  | var : String → Term
  | abs : String → Term → Term
  | app : Term → Term → Term
```

對照 Python 版：

| Python | Lean | 意義 |
| :--- | :--- | :--- |
| `Var(name)` | `Term.var x` | 變數 `x` |
| `Abs(param, body)` | `Term.abs x b` | 抽象 `λx. b` |
| `App(func, arg)` | `Term.app f a` | 應用 `f a` |

輔助建構子：

```lean
def v   (x : String) : Term := .var x
def lam (x : String) (b : Term) : Term := .abs x b
def ap  (f a : Term) : Term := .app f a
```

例如 `λx. λy. x` 寫成 `lam "x" (lam "y" (v "x"))`。

---

## 3. 自由變數與「避免變數捕獲」的代入

### 自由變數

```lean
def freeVars : Term → List String
  | .var x   => [x]
  | .abs x b => (freeVars b).filter (fun y => y != x)
  | .app f a => freeVars f ++ freeVars a
```

`λx. b` 要把被綁定的 `x` 從自由變數中濾掉。

### 代入

`subst e x s` 代表 `e[x := s]`。困難點是：直接代入可能讓 `s` 裡的自由變數被 `λ` 捕捉。

例如把 `(λx. x y)` 中的 `y` 換成 `x`：

- 直接代入得到 `λx. x x` ← **錯**，外面的 `x` 被 `λx` 捕捉了。
- 正確做法先把綁定變數改名（alpha-conversion），得到 `λx₀. x₀ x`。

本實作不用「先改名再代入」的兩趟寫法，而是用一個對應表 `σ` **一趟完成**：

```lean
def substWith (σ : List (String × Term)) (counter : Nat) : Term → Term × Nat
  | .var x =>
      match σ.lookup x with
      | some e => (e, counter)      -- 查表命中：換成對應項
      | none   => (.var x, counter)
  | .app f a => ...
  | .abs y b =>
      -- 若某個替代項的自由變數含有 y，先替 y 取一個新鮮名字
      if replFV.contains y then
        let (y', c1) := freshName used y counter
        let (b', c2) := substWith ((y, .var y') :: σ) c1 b
        (.abs y' b', c2)
      -- 否則保留原名，並加入 y ↦ y 的「身分對應」遮蔽外層對應
      else
        let (b', c1) := substWith ((y, .var y) :: σ) counter b
        (.abs y b', c1)
```

- `σ` 查表時「最前面優先」，因此內層 `λ` 可以遮蔽外層同名變數。
- 只有在真的會捕捉時才改名，所以輸出通常和原本變數名稱一致。
- `freshName` 會避開所有出現過的名字（`allVars`），確保新名字絕不撞名。
- 這個寫法對 `Term` 的結構遞迴，Lean 可以自動證明它會停機，**不需要 `partial`**。

葉配輸出（執行檔案的實際結果）：

```text
(λx. x y)[y:=z] = λx. x z
(λx. x y)[y:=x] = λx_0. x_0 x
```

---

## 4. β-歸約：正規序（normal order）

`step` 執行單步 β-歸約，原則是 **最外層、最左邊的 redex 優先**：

```lean
def step : Term → Option Term
  | .var _ => none
  | .abs x b => (step b).map (fun b' => .abs x b')
  | .app f a =>
      match f with
      | .abs x b => some (subst b x a)          -- (λx. b) a → b[x:=a]
      | _ =>
          match step f with                     -- 先化簡函式位置
          | some f' => some (.app f' a)
          | none    => (step a).map (fun a' => .app f a') -- 再化簡參數
```

- `step` 只做「一步」，對 `Term` 結構遞迴，是 Lean 的**總函數**（一定停機）。
- `normalize fuel e` 反覆套用 `step`，用 `fuel`（步數上限）避免像 Ω-combinator 這種發散程式卡死。
- `trace fuel e` 把每一步收集成 `List Term`，`runTrace` 再印出完整推導。

例子（`(SUCC ZERO)` 化簡成 `ONE`）：

```text
Step 0: (λn. λf. λx. f (n f x)) (λf. λx. x)
Step 1: => λf. λx. f ((λf. λx. x) f x)
Step 2: => λf. λx. f ((λx. x) x)
Step 3: => λf. λx. f x
```

而 `Ω = (λx. x x)(λx. x x)` 每一步都只會變回自己，永遠到不了正規形式；
測試 7 用 `fuel = 5` 讓它停下來示範這件事。

---

## 5. 有名稱的巨集與 Church encoding

`defs` 是一張「名稱 → λ-項」的表；`expand` 會把測試式中的 `v "PLUS"` 這類名稱遞迴展開：

```lean
def defs : List (String × Term) :=
  [ ("TRUE", TRUE), ("FALSE", FALSE), ("NOT", NOT), ...
  , ("ZERO", ZERO), ("ONE", ONE), ("SUCC", SUCC), ("PLUS", PLUS), ... ]
```

定義的 Church 項：

| 名稱 | λ-項 |
| :--- | :--- |
| `TRUE` | `λx. λy. x` |
| `FALSE` | `λx. λy. y` |
| `NOT` | `λb. b FALSE TRUE` |
| `AND` | `λp. λq. p q FALSE` |
| `OR` | `λp. λq. p TRUE q` |
| `ZERO` | `λf. λx. x` |
| `ONE` | `λf. λx. f x` |
| `TWO` | `λf. λx. f (f x)` |
| `THREE` | `λf. λx. f (f (f x))` |
| `SUCC` | `λn. λf. λx. f (n f x)` |
| `PLUS` | `λm. λn. λf. λx. m f (n f x)` |
| `MULT` | `λm. λn. λf. m (n f)` |
| `EXP` | `λm. λn. n m` |

---

## 6. 自動驗證 Church 算術

Church 數的正規形式一定是 `λf. λx. body`，其中 `f` 被套用幾次就是該數字。
因此可以用 `churchToNat` 把結果「數」回來：

```lean
def churchToNat : Term → Option Nat
  | .abs f (.abs _ body) => some (countVar f body)
  | _                    => none
```

實際輸出：

```text
SUCC ZERO                 = 1
PLUS ONE TWO              = 3
MULT TWO THREE            = 6
PLUS TWO (MULT TWO THREE) = 8
EXP TWO THREE             = 8
```

這比只看 pretty printer 的字串更可靠：即使 alpha-conversion 把變數改成
`f_0`、`x_1`，數出來的數字仍然正確。

---

## 7. Lean 版和 Python 版有什麼不同？

| 面向 | Python 版（作業 06） | Lean 版（本作業） |
| :--- | :--- | :--- |
| 語法樹 | class `Expr` 與子類別 | `inductive Term` |
| 輸入 | 手寫 tokenizer + recursive-descent parser | 直接用 `lam` / `ap` 建構（不用 parser） |
| 代入 | 先 alpha-rename 再代入（兩趟） | 用 `σ` 對應表一趟完成 |
| 終止性 | 靠 `max_steps` 避免發散 | `step` 是總函數；`normalize` / `trace` 用 `fuel` |
| 驗證 | `print` 看輸出 | `#eval` 抽樣 ＋ `example ... := by decide` 讓 kernel 全量驗證 |
| 安全性 | 執行期才可能出錯 | 型別與結構遞迴在編譯期就檢查 |

### 用 kernel 驗證，而不只是抽樣

檔案最後有幾個 `example`，用 `decide` 讓 Lean 的核心檢查器直接計算並確認：

```lean
example : freeVars I = [] := by decide

example : step (ap I (v "a")) = some (v "a") := by decide

example : subst (lam "x" (ap (v "x") (v "y"))) "y" (v "x")
            = lam "x_0" (ap (v "x_0") (v "x")) := by decide

example : churchToNat (normalize 20 (ap (ap PLUS ONE) TWO)) = some 3 := by
  decide
```

這些不是「跑一次看看」，而是 Lean 檢查了一個對所有情況都成立的證明項
（此處命題的兩邊都是封閉項，`decide` 會把它們算成同一個值）。
這是作業 13 談的「命題即型別、證明即程式」在 λ-演算上的實際應用。

---

## 8. 已知限制

1. **無類型 λ-演算**：`Term` 沒有型別標註，所以可以寫出 `x x` 這種自我應用，也可以寫出不停機的 Ω。
2. **Fuel 是上限，不是保證**：`normalize fuel e` 在 `fuel` 用完時會直接回傳當時的項；對會停機的項只要 fuel 夠大就會得到正規形式。
3. **名稱式表示**：為了讓追蹤輸出可讀，使用有名稱的變數與 alpha-conversion；若要更嚴謹，可改用 de Bruijn indices，代入就完全不需要改名。
4. **`expand` 沒有做變數衛生（hygiene）**：若某個被綁定變數剛好和巨集名稱同名（例如 `λTRUE. ...`），展開時會誤展開。本檔案一律用小寫 `x, y, f, n` 當綁定變數，巨集名稱用大寫，因此不會衝突。

---

> 本 README 與 `lambda_calculus.lean` 由 opencode 撰寫，已用本機 Lean 4.36 實際編譯執行驗證。
