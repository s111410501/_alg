/-!
# 03_lists_sort.lean ─ 串列與排序（含正確性證明）

前半段用 Lean 當程式語言寫「插入排序」並實際跑出來；
後半段證明這個排序「不會改變長度」——這是真正的形式化驗證，
一般程式語言做不到（你只能用測試「大概相信」它是對的）。

在終端機執行：`lean 03_lists_sort.lean`
-/

-- ── 1. 插入排序 ─────────────────────────────────────────
-- insert x xs：把 x 插進「已排序」的 xs，保持排序
def insert (x : Nat) : List Nat → List Nat
  | []      => [x]
  | y :: ys => if x ≤ y then x :: y :: ys else y :: insert x ys

-- insertionSort：從空串列開始，每次插一個元素
def insertionSort : List Nat → List Nat
  | []      => []
  | x :: xs => insert x (insertionSort xs)

#eval insertionSort [5, 3, 8, 1, 9, 2, 7]   -- [1, 2, 3, 5, 7, 8, 9]
#eval insertionSort []                        -- []
#eval insertionSort [4, 4, 2, 2]              -- [2, 2, 4, 4]

-- ── 2. 證明：插入一個元素後，長度剛好 +1 ────────────────
theorem length_insert (x : Nat) (xs : List Nat) :
    (insert x xs).length = xs.length + 1 := by
  induction xs with
  | nil =>
      rfl
  | cons y ys ih =>
      -- 把 insert 依定義展開，再對 if 條件分兩種情況討論
      show (if x ≤ y then x :: y :: ys else y :: insert x ys).length
             = (y :: ys).length + 1
      split
      · -- 情況一：x ≤ y，結果是 x :: y :: ys
        rfl
      · -- 情況二：x > y，結果是 y :: insert x ys
        simp [ih]

-- ── 3. 證明：排序後長度不變 ─────────────────────────────
-- 有了上一個引理，這個歸納證明就很短。
theorem length_insertionSort (xs : List Nat) :
    (insertionSort xs).length = xs.length := by
  induction xs with
  | nil =>
      rfl
  | cons x xs ih =>
      show (insert x (insertionSort xs)).length = (x :: xs).length
      rw [length_insert, ih]
      rfl

-- ── 4. 也證明一些基本性質：reverse 的長度不變 ───────────
theorem length_reverse (xs : List Nat) :
    xs.reverse.length = xs.length := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      simp [List.reverse_cons, ih]

-- 這些定理都通過 Lean 的型別檢查，代表「對所有可能的輸入」都成立，
-- 而不是只測了幾組範例。
