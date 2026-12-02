/-!
# 02_proofs.lean ─ 定理證明入門

Lean 最特別的地方：它同時是「程式語言」也是「證明助理」。
核心思想是 **Curry–Howard 對應**：
  * 一個「命題（Prop）」就是一個「型別（Type）」；
  * 一個「證明」就是該型別的一個「值（程式）」。
所以「證明定理」跟「寫一個符合型別的程式」是同一件事。

在終端機執行：`lean 02_proofs.lean`
-/

-- ── 1. 第一個定理 ───────────────────────────────────────
-- theorem 名稱 : 命題 := 證明
theorem two_add_two : 2 + 2 = 4 := by
  decide        -- `decide` 對「可判定」的有限命題直接暴力驗證

-- rfl（reflexivity，反身性）：兩邊「定義上」相等時可用
example : 2 + 2 = 4 := rfl

-- ── 2. 命題邏輯：證明其實就是「函數」 ───────────────────
-- 「若 P 則 Q」寫成 P → Q，證明它 = 寫一個「拿 P 的證明、回傳 Q 的證明」的函數。
-- 下面的定理就是 Modus Ponens（肯定前件）：
theorem modus_ponens (P Q : Prop) (hp : P) (h : P → Q) : Q := by
  exact h hp      -- h 是「P → Q」這個函數，套用到 hp（P 的證明）就得到 Q 的證明

-- 也可以用 apply / intro 一步步來：
theorem modus_ponens' (P Q : Prop) (h : P → Q) (hp : P) : Q := by
  apply h         -- 目標 Q，而 h : P → Q，於是把目標換成 P
  exact hp        -- 再提供 P 的證明

-- intro 用來證明「若…則…」（把前提搬到假設裡）：
theorem identity (P : Prop) : P → P := by
  intro hp        -- 假設 hp : P
  exact hp        -- 目標也是 P，直接用 hp

-- ── 3. simp：用已知等式化簡目標 ─────────────────────────
-- `n + 0 = n` 正是 Nat.add_zero，simp 會自動套用這類引理
example (n : Nat) : n + 0 = n := by
  simp

-- ── 4. omega：自動證明「線性算術」 ──────────────────────
-- 只要命題是加減、比較這類線性整數/自然數運算，omega 多半能直接解。
example (a b : Nat) : a + b = b + a := by
  omega

example (a b c : Nat) (h : a = b) : a + c = b + c := by
  omega

-- ── 5. 歸納法（induction）────────────────────────────────
-- 對自然數證明「所有 n 都成立」時，用數學歸納法：
--   基底：n = 0 成立；步驟：假設 k 成立，證明 k+1 也成立。
--
-- 先定義一個遞迴函數 double
def double : Nat → Nat
  | 0     => 0
  | n + 1 => double n + 2

-- 證明：對所有 n，double n = 2 * n
theorem double_eq_two_mul : ∀ n, double n = 2 * n := by
  intro n
  induction n with
  | zero =>
      -- 基底情況 n = 0
      rfl
  | succ k ih =>
      -- 步驟：k 的情況叫 ih（歸納假設：double k = 2 * k）
      simp [double]      -- 把 double (k+1) 展開成 double k + 2
      omega              -- 搭配 ih 解線性算術

-- 另一個常見例子：加法結合律，故意用歸納法手動證明
theorem my_add_assoc (a b c : Nat) : a + b + c = a + (b + c) := by
  induction a with
  | zero => simp
  | succ k ih => simp [Nat.succ_add, ih] <;> omega

-- ── 6. 用 rw 改寫 ───────────────────────────────────────
-- rw [h] 把目標中的某段依等式 h 換掉
example (a b : Nat) (h : a = b) : a + a = b + b := by
  rw [h]          -- 把所有的 a 換成 b，目標變成 b + b = b + b，rw 會自動收尾
