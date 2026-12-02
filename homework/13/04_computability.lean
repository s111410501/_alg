/-!
# 04_computability.lean ─ 用 Lean 談「計算」本身

這個檔案呼應作業 12 的計算理論主題：
  1. 用函數實作 Church 數（λ-Calculus 的整數表示）；
  2. 實作一台「二進位加一」圖靈機的核心邏輯；
  3. 說明 Lean 的「總函數」限制與停機問題的關係。

在終端機執行：`lean 04_computability.lean`
-/

/- ── 1. Church 數：用「函數套用幾次」表示數字 ─────────────
   Church 數 n 就是「把 f 套用 n 次」：
     c n f x = f (f ( ... (f x) ... ))   （共 n 個 f）
   這是 λ-Calculus 裡表示自然數的經典手法。 -/

-- 先把「f 套用 n 次」寫成遞迴函數
def iterate {α : Type} (f : α → α) : Nat → α → α
  | 0,     x => x
  | n + 1, x => f (iterate f n x)

-- Church 數（這裡固定作用在 Nat 上，方便示範）
abbrev Church := (Nat → Nat) → Nat → Nat

def toChurch (n : Nat) : Church :=
  fun f x => iterate f n x

def fromChurch (c : Church) : Nat :=
  c (fun n => n + 1) 0

-- 驗證：轉過去再轉回來，得到原來的數字
#eval fromChurch (toChurch 5)              -- 5
#eval fromChurch (fun f x => f (f (f x)))  -- 3，手寫的 Church 數 3

-- Church 數的加法：c 作用在「d 已經處理過的結果」上
def churchAdd (c d : Church) : Church :=
  fun f x => c f (d f x)

-- Church 數的乘法
def churchMul (c d : Church) : Church :=
  fun f => c (d f)

#eval fromChurch (churchAdd (toChurch 2) (toChurch 3))   -- 5
#eval fromChurch (churchMul (toChurch 3) (toChurch 4))   -- 12

/- ── 2. 圖靈機的「二進位加一」核心邏輯 ──────────────────
   一台圖靈機 = 無限紙帶 + 讀寫頭 + 狀態轉移。
   「加一」時讀寫頭從最低位往左掃：
     遇到 0 就改成 1 並停止進位；
     遇到 1 就改成 0，繼續往高位進位。
   這裡用 Bool 串列代表紙帶上的位元（true = 1）。 -/

-- 紙帶用「最高位在前」的 List Bool 表示，例如 [true,false,true,true] = 1011
def bitsToNat (bits : List Bool) : Nat :=
  bits.foldl (fun acc b => acc * 2 + (if b then 1 else 0)) 0

def natToBits (n : Nat) : List Bool :=
  -- 用除 2 取餘數的方式產生位元（低位先出現，最後反轉）
  let rec go : Nat → List Bool
    | 0 => []
    | k + 1 => (((k + 1) % 2) == 1) :: go ((k + 1) / 2)
  if n == 0 then [false] else (go n).reverse

-- 二進位加一（從最低位開始，遇 0 進位停止）
def incrBits (bits : List Bool) : List Bool :=
  let lowFirst := bits.reverse        -- 反轉成「低位在前」方便往高位掃
  let rec carry : List Bool → List Bool
    | []            => [true]                      -- 全部都是 1，進位多一位
    | false :: rest => true :: rest                -- 遇到 0：變 1，停止進位
    | true  :: rest => false :: carry rest          -- 遇到 1：變 0，繼續進位
  (carry lowFirst).reverse

-- 驗證：1011 (11) + 1 = 1100 (12)
#eval incrBits [true, false, true, true]
#eval bitsToNat (incrBits [true, false, true, true])   -- 12

-- 驗證：111 (7) + 1 = 1000 (8)，會多一位
#eval bitsToNat (incrBits [true, true, true])          -- 8

-- 對一串數字自動測試「加一」的正確性
#eval (List.range 8).map (fun n => bitsToNat (incrBits (natToBits n)))
-- 應得到 [1, 2, 3, 4, 5, 6, 7, 8]

/- ── 3. 為什麼 Lean 不能直接寫「不會停機的程式」？ ────────
   Lean 要求每個 def 都是「總函數（total）」：必須能證明它會停機。
   所以像 Y-Combinator 那種可能無限遞迴的表示法，不能直接寫成一般 def。
   這正是停機問題（Halting Problem）在語言設計上的具體反映：
   如果允許任意遞迴，就無法保證每個函數都能算出結果。

   若真的需要「可能不停機」的程式，可以用 partial def，
   但它就「不保證停機」，因此不能拿來做證明。 -/

-- 下面這個函數永遠不會停，所以只能用 partial 定義
partial def loopForever (n : Nat) : Nat := loopForever (n + 1)

-- 只檢查它的型別（千萬不要 #eval，會當掉！）
#check loopForever
