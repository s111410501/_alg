/-!
# lambda_calculus.lean ─ 用 Lean 重做無類型 λ-演算

這是作業 14，把作業 06 的 Python λ-演算解譯器改用 Lean 4 重做。
內容包含：

  1. λ-項的抽象語法樹（Var / Abs / App）
  2. 自由變數、避免變數捕獲的代入（alpha-conversion）
  3. 正規序（normal order）的 β-歸約，以及逐步追蹤
  4. 有名稱的巨集定義（TRUE / FALSE / ZERO / SUCC / PLUS ...）
  5. Church 布林與 Church 數的實際測試

在終端機執行：`lean lambda_calculus.lean`

註：Lean 的型別系統讓我省略了 Python 版的手寫 parser ——
λ-項直接就是歸納型別 `Term` 的值，用 `lam` / `ap` 就能建構。
-/

-- ═══════════════════════════════════════════════════════════
-- 1. 抽象語法樹
-- ═══════════════════════════════════════════════════════════

/-- 無類型 λ-項：
    * `var x`   ：變數 x
    * `abs x b` ：抽象 λx. b
    * `app f a` ：應用 f a -/
inductive Term where
  | var : String → Term
  | abs : String → Term → Term
  | app : Term → Term → Term
deriving BEq, DecidableEq

namespace Term

/-- 變數 -/
def v (x : String) : Term := .var x
/-- 抽象 λx. b -/
def lam (x : String) (b : Term) : Term := .abs x b
/-- 應用 f a -/
def ap (f a : Term) : Term := .app f a

-- ═══════════════════════════════════════════════════════════
-- 2. 自由變數與代入
-- ═══════════════════════════════════════════════════════════

/-- 收集項中所有出現的變數名稱（含被綁定的），
    用來挑選「絕對不會撞名」的新變數。 -/
def allVars : Term → List String
  | .var x   => [x]
  | .abs x b => x :: allVars b
  | .app f a => allVars f ++ allVars a

/-- 項的自由變數。`abs x b` 要把被綁定的 `x` 移除。 -/
def freeVars : Term → List String
  | .var x   => [x]
  | .abs x b => (freeVars b).filter (fun y => y != x)
  | .app f a => freeVars f ++ freeVars a

/-- 從 `base_k`, `base_(k+1)`, ... 中挑一個不在 `used` 裡的名字。
    用 `fuel` 保證一定會停機：最多嘗試 `used.length + 1` 次。 -/
def freshName (used : List String) (base : String) (start : Nat) : String × Nat :=
  let rec go (k : Nat) : Nat → String × Nat
    | 0 => (base ++ "_" ++ toString k, k + 1)
    | fuel + 1 =>
      let cand := base ++ "_" ++ toString k
      if used.contains cand then go (k + 1) fuel
      else (cand, k + 1)
  go start (used.length + 1)

/-- `substWith σ counter e` 把 `e` 中自由出現的變數依 `σ` 取代。
    `σ` 是一串「變數 ↦ 項」的對應，查表時最前面的優先（可遮蔽舊對應）。

    `abs y b` 的處理是避免變數捕獲的關鍵：
    * 若某個替代項的自由變數含有 `y`，直接代入會被 `λy` 捕捉，
      所以先把綁定變數改名成新鮮的 `y'`；
    * 否則保留原名，並加入 `y ↦ y` 這筆「身分對應」，
      讓 `y` 在這裡被綁定、不會被外層的對應誤代入。 -/
def substWith (σ : List (String × Term)) (counter : Nat) : Term → Term × Nat
  | .var x =>
      match σ.lookup x with
      | some e => (e, counter)
      | none   => (.var x, counter)
  | .app f a =>
      let (f', c1) := substWith σ counter f
      let (a', c2) := substWith σ c1 a
      (.app f' a', c2)
  | .abs y b =>
      let repls  := σ.map (fun p => p.2)
      let replFV := repls.foldl (fun acc e => acc ++ freeVars e) []
      if replFV.contains y then
        let used := (y :: allVars b) ++ (replFV ++ σ.map (fun p => p.1))
        let (y', c1) := freshName used y counter
        let (b', c2) := substWith ((y, .var y') :: σ) c1 b
        (.abs y' b', c2)
      else
        let (b', c1) := substWith ((y, .var y) :: σ) counter b
        (.abs y b', c1)

/-- 單一變數的代入：`subst e x s` 就是 `e[x := s]`。 -/
def subst (e : Term) (x : String) (s : Term) : Term :=
  (substWith [(x, s)] 0 e).1

-- ═══════════════════════════════════════════════════════════
-- 3. Pretty printer
-- ═══════════════════════════════════════════════════════════

/-- 把 λ-項印成習慣的語法：λx. body、f a、(λx. x) y … -/
def pretty : Term → String
  | .var x   => x
  | .abs x b => "λ" ++ x ++ ". " ++ pretty b
  | .app f a =>
      let fs :=
        match f with
        | .abs _ _ => "(" ++ pretty f ++ ")"
        | _        => pretty f
      let as :=
        match a with
        | .var _ => pretty a
        | _      => "(" ++ pretty a ++ ")"
      fs ++ " " ++ as

instance : Repr Term := ⟨fun e _ => e.pretty⟩
instance : ToString Term := ⟨Term.pretty⟩

end Term

open Term

-- ═══════════════════════════════════════════════════════════
-- 4. β-歸約引擎（正規序：最外層、最左邊的 redex 優先）
-- ═══════════════════════════════════════════════════════════

/-- 執行「一步」β-歸約；若已是正規形式則回傳 `none`。 -/
def step : Term → Option Term
  | .var _ => none
  | .abs x b => (step b).map (fun b' => .abs x b')
  | .app f a =>
      match f with
      | .abs x b => some (subst b x a)          -- 最外層 redex
      | _ =>
          match step f with                     -- 先化簡函式位置
          | some f' => some (.app f' a)
          | none =>
              (step a).map (fun a' => .app f a') -- 再化簡參數位置

/-- 規則性地跑 `fuel` 步；步數用完就停（避免發散程式卡死）。 -/
def normalize : Nat → Term → Term
  | 0,     e => e
  | n + 1, e =>
      match step e with
      | some e' => normalize n e'
      | none    => e

/-- 把每一步的項收集成串列，方便印出完整推導過程。 -/
def trace : Nat → Term → List Term
  | 0,     e => [e]
  | n + 1, e =>
      match step e with
      | none    => [e]
      | some e' => e :: trace n e'

-- ═══════════════════════════════════════════════════════════
-- 5. 有名稱的巨集定義（對應 Python 版的 env）
-- ═══════════════════════════════════════════════════════════

/-- 查詢環境中的名稱。 -/
def lookupDef (env : List (String × Term)) (x : String) : Option Term :=
  env.lookup x

/-- 把自訂名稱展開成它對應的 λ-項（用 fuel 防止循環定義）。 -/
def expand (env : List (String × Term)) : Nat → Term → Term
  | 0, e => e
  | n + 1, e =>
      match e with
      | .var x =>
          match lookupDef env x with
          | some body => expand env n body
          | none      => .var x
      | .abs x b => .abs x (expand env n b)
      | .app f a => .app (expand env n f) (expand env n a)

/-- 恆等函式 I = λx. x -/
def I     : Term := lam "x" (v "x")

-- ── Church 布林 ─────────────────────────────────────────
/-- TRUE  = λx. λy. x -/
def TRUE  : Term := lam "x" (lam "y" (v "x"))
/-- FALSE = λx. λy. y -/
def FALSE : Term := lam "x" (lam "y" (v "y"))
/-- NOT   = λb. b FALSE TRUE -/
def NOT   : Term := lam "b" (ap (ap (v "b") FALSE) TRUE)
/-- AND   = λp. λq. p q FALSE -/
def AND   : Term := lam "p" (lam "q" (ap (ap (v "p") (v "q")) FALSE))
/-- OR    = λp. λq. p TRUE q -/
def OR    : Term := lam "p" (lam "q" (ap (ap (v "p") TRUE) (v "q")))

-- ── Church 數 ───────────────────────────────────────────
/-- ZERO = λf. λx. x -/
def ZERO  : Term := lam "f" (lam "x" (v "x"))
/-- ONE  = λf. λx. f x -/
def ONE   : Term := lam "f" (lam "x" (ap (v "f") (v "x")))
/-- TWO  = λf. λx. f (f x) -/
def TWO   : Term := lam "f" (lam "x" (ap (v "f") (ap (v "f") (v "x"))))
/-- THREE = λf. λx. f (f (f x)) -/
def THREE : Term := lam "f" (lam "x" (ap (v "f") (ap (v "f") (ap (v "f") (v "x")))))
/-- SUCC = λn. λf. λx. f (n f x) -/
def SUCC  : Term :=
  lam "n" (lam "f" (lam "x" (ap (v "f") (ap (ap (v "n") (v "f")) (v "x")))))
/-- PLUS = λm. λn. λf. λx. m f (n f x) -/
def PLUS  : Term :=
  lam "m" (lam "n" (lam "f" (lam "x"
    (ap (ap (v "m") (v "f")) (ap (ap (v "n") (v "f")) (v "x"))))))
/-- MULT = λm. λn. λf. m (n f) -/
def MULT  : Term :=
  lam "m" (lam "n" (lam "f" (ap (v "m") (ap (v "n") (v "f")))))
/-- EXP = λm. λn. n m -/
def EXP   : Term :=
  lam "m" (lam "n" (ap (v "n") (v "m")))

/-- 全域定義表（順序無關，`expand` 會遞迴展開）。 -/
def defs : List (String × Term) :=
  [ ("I", I)
  , ("TRUE", TRUE), ("FALSE", FALSE)
  , ("NOT", NOT), ("AND", AND), ("OR", OR)
  , ("ZERO", ZERO), ("ONE", ONE), ("TWO", TWO), ("THREE", THREE)
  , ("SUCC", SUCC), ("PLUS", PLUS), ("MULT", MULT), ("EXP", EXP) ]

-- ═══════════════════════════════════════════════════════════
-- 6. 輔助驗證：把 Church 數還原成 Nat
-- ═══════════════════════════════════════════════════════════

/-- 數一個變數在項中「自由」出現的次數。 -/
def countVar (x : String) : Term → Nat
  | .var y   => if y == x then 1 else 0
  | .abs y b => if y == x then 0 else countVar x b
  | .app f a => countVar x f + countVar x a

/-- Church 數的正規形式是 `λf. λx. body`；body 中 `f` 出現幾次就是數字。 -/
def churchToNat : Term → Option Nat
  | .abs f (.abs _ body) => some (countVar f body)
  | _                    => none

/-- 把 `Option Nat` 印得漂亮一點（避免 `some` 這種建構子名稱）。 -/
def showNat : Option Nat → String
  | some n => toString n
  | none   => "（不是 Church 數）"

/-- 印出「輸入 → 展開 → 逐步歸約」的完整追蹤。 -/
def runTrace (title : String) (e : Term) (fuel : Nat := 40) : IO Unit := do
  let expanded := expand defs 100 e
  IO.println s!""
  IO.println s!"\n>>> {title}"
  IO.println s!"【原始輸入】    : {e}"
  IO.println s!"【展開全域定義】: {expanded}"
  let mut n := 1
  match trace fuel expanded with
  | [] => pure ()
  | first :: rest =>
      IO.println s!"  Step 0: {first}"
      for t in rest do
        IO.println s!"  Step {n}: => {t}"
        n := n + 1

-- ═══════════════════════════════════════════════════════════
-- 7. 測試
-- ═══════════════════════════════════════════════════════════

-- 代入與 alpha-conversion
#eval IO.println s!"(λx. x y)[y:=z] = {subst (lam "x" (ap (v "x") (v "y"))) "y" (v "z")}"
#eval IO.println s!"(λx. x y)[y:=x] = {subst (lam "x" (ap (v "x") (v "y"))) "y" (v "x")}  -- x 被改名，避免捕捉"

-- 逐步歸約
#eval runTrace "測試 1：恆等應用 (I a)" (ap (v "I") (v "a"))
#eval runTrace "測試 2：布林選擇 ((TRUE A) B) 應得到 A"
  (ap (ap (v "TRUE") (v "A")) (v "B"))
#eval runTrace "測試 3：後繼函式 (SUCC ZERO) 應得到 ONE"
  (ap (v "SUCC") (v "ZERO"))
#eval runTrace "測試 4：加法 ((PLUS ONE) TWO) 應得到 THREE"
  (ap (ap (v "PLUS") (v "ONE")) (v "TWO"))
#eval runTrace "測試 5：布林反運算 (NOT FALSE) 應得到 TRUE"
  (ap (v "NOT") (v "FALSE"))
#eval runTrace "測試 6：乘法 ((MULT TWO) THREE) 應得到 6"
  (ap (ap (v "MULT") (v "TWO")) (v "THREE"))

-- ── 用「還原成 Nat」自動驗證 Church 算術 ────────────────
def evalTerm (e : Term) : Term := normalize 500 (expand defs 100 e)

#eval IO.println s!"SUCC ZERO                 = {showNat (churchToNat (evalTerm (ap (v "SUCC") (v "ZERO"))))}"
#eval IO.println s!"PLUS ONE TWO              = {showNat (churchToNat (evalTerm (ap (ap (v "PLUS") (v "ONE")) (v "TWO"))))}"
#eval IO.println s!"MULT TWO THREE            = {showNat (churchToNat (evalTerm (ap (ap (v "MULT") (v "TWO")) (v "THREE"))))}"
#eval IO.println s!"PLUS TWO (MULT TWO THREE) = {showNat (churchToNat (evalTerm (ap (ap (v "PLUS") (v "TWO")) (ap (ap (v "MULT") (v "TWO")) (v "THREE")))))}"
#eval IO.println s!"EXP TWO THREE             = {showNat (churchToNat (evalTerm (ap (ap (v "EXP") (v "TWO")) (v "THREE"))))}"

-- ── 不會停機的 Ω-combinator：用 fuel 讓它停下來示範 ─────
def OMEGA : Term :=
  ap (lam "x" (ap (v "x") (v "x"))) (lam "x" (ap (v "x") (v "x")))

#eval runTrace "測試 7：Ω = (λx. x x)(λx. x x) 永遠不會到正規形式" OMEGA 5

-- ═══════════════════════════════════════════════════════════
-- 8. 用 Lean 的 kernel 直接驗證幾個性質（不只是 #eval 抽樣）
-- ═══════════════════════════════════════════════════════════

example : freeVars I = [] := by decide

example : step (ap I (v "a")) = some (v "a") := by decide

example : subst (lam "x" (ap (v "x") (v "y"))) "y" (v "x")
            = lam "x_0" (ap (v "x_0") (v "x")) := by decide

example : churchToNat (normalize 20 (ap (ap PLUS ONE) TWO)) = some 3 := by
  decide
