/-!
# 01_basics.lean ─ Lean 4 基礎語法

這個檔案示範 Lean 當成「一般程式語言」的用法：
定義函數、模式比對、結構（struct）、歸納型別（inductive）。

用 `#eval` 可以讓 Lean 立刻把一個表達式的「值」算出來。
在終端機執行：`lean 01_basics.lean`
-/

-- ── 1. 最基本的計算 ──────────────────────────────────────
-- #eval 會「求值」後印出結果（像 Python 的 print(repr(...))）
#eval 2 + 3 * 4          -- 14，遵循一般運算優先序
#eval 10 / 3             -- 3，Nat 的整數除法（無條件捨去）
#eval (2 : Int) - 5      -- -3，Int 才有負數

-- ── 2. 定義函數 ─────────────────────────────────────────
-- def 名稱 (參數 : 型別) : 回傳型別 := 內容
def square (n : Nat) : Nat := n * n

#eval square 12          -- 144

-- 條件判斷用 if ... then ... else ...
def myAbs (n : Int) : Int :=
  if n < 0 then -n else n

#eval myAbs (-7)         -- 7

-- ── 3. 模式比對（pattern matching）＋ 遞迴 ───────────────
-- Lean 的函數是「總函數（total）」：每個情況都必須有對應分支，
-- 因此不會像一般語言那樣因為漏寫而當掉，也保證一定停機（後面會談）。
def factorial : Nat → Nat
  | 0     => 1
  | n + 1 => (n + 1) * factorial n

#eval factorial 10       -- 3628800

-- 費氏數列：注意 `n + 2` 這種寫法代表「至少 2 的自然數」
def fib : Nat → Nat
  | 0     => 0
  | 1     => 1
  | n + 2 => fib (n + 1) + fib n

#eval fib 20             -- 6765

-- ── 4. 結構（structure）：把多個欄位包成一個型別 ────────
structure Point where
  x : Int
  y : Int
deriving Repr            -- 自動產生「可印出」的實作

def Point.plus (p q : Point) : Point :=
  { x := p.x + q.x, y := p.y + q.y }

#eval Point.plus ⟨1, 2⟩ ⟨3, 4⟩   -- { x := 4, y := 6 }

-- ── 5. 歸納型別（inductive）：自己定義「有哪些值」 ──────
-- 這是 Lean 能用來描述數學物件、並做證明歸納的核心機制。
inductive Color where
  | red
  | green
  | blue
deriving Repr

def Color.toChinese : Color → String
  | .red   => "紅"
  | .green => "綠"
  | .blue  => "藍"

#eval Color.toChinese Color.green   -- "綠"

-- ── 6. 高階函數：函數可以當參數或回傳值 ─────────────────
-- List.map 對串列每個元素套用一個函數
#eval [1, 2, 3, 4].map (fun x => x * x)      -- [1, 4, 9, 16]

-- List.filter 只留下滿足條件的元素
#eval (List.range 10).filter (fun x => x % 2 == 0)  -- [0, 2, 4, 6, 8]

-- foldl 由左往右把串列「摺疊」成一個值（這裡求總和）
#eval [1, 2, 3, 4, 5].foldl (fun acc x => acc + x) 0  -- 15
