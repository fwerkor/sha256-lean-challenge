import Std

namespace Challenge

abbrev Message := List Nat

structure Digest where
  a : Nat
  b : Nat
  c : Nat
  d : Nat
  e : Nat
  f : Nat
  g : Nat
  h : Nat
  deriving Repr, DecidableEq, BEq

def word (n : Nat) : Nat := n % 0x100000000
def add (a b : Nat) : Nat := word (a + b)
def ror (x n : Nat) : Nat :=
  word ((x >>> n) ||| (x <<< (32 - n)))
def big0 (x : Nat) : Nat := ror x 2 ^^^ ror x 13 ^^^ ror x 22
def big1 (x : Nat) : Nat := ror x 6 ^^^ ror x 11 ^^^ ror x 25
def small0 (x : Nat) : Nat := ror x 7 ^^^ ror x 18 ^^^ (x >>> 3)
def small1 (x : Nat) : Nat := ror x 17 ^^^ ror x 19 ^^^ (x >>> 10)
def choose (x y z : Nat) : Nat := (x &&& y) ^^^ ((x ^^^ 0xffffffff) &&& z)
def majority (x y z : Nat) : Nat := (x &&& y) ^^^ (x &&& z) ^^^ (y &&& z)

def initial : Digest :=
  ⟨0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
   0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19⟩

def constants : List Nat :=
  [0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
   0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
   0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
   0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
   0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
   0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
   0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
   0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
   0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
   0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
   0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
   0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
   0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
   0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
   0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
   0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]

def validBytes (m : Message) : Bool :=
  m.all (fun b => decide (b < 256)) && decide (m.length < 2^61)

def pad (m : Message) : Message :=
  let zeros := (119 - m.length % 64) % 64
  let bits := 8 * m.length
  m ++ [128] ++ List.replicate zeros 0 ++
    (List.range 8).map (fun i => (bits >>> (8 * (7-i))) % 256)

def getWord (xs : List Nat) (i : Nat) : Nat := xs[i]?.getD 0

def readWord (block : Message) (i : Nat) : Nat :=
  let j := 4*i
  word ((getWord block j <<< 24) + (getWord block (j+1) <<< 16) +
        (getWord block (j+2) <<< 8) + getWord block (j+3))

def schedule (block : Message) : List Nat :=
  (List.range 48).foldl
    (fun w j =>
      let i := j + 16
      w ++ [word (small1 (getWord w (i-2)) + getWord w (i-7) +
                   small0 (getWord w (i-15)) + getWord w (i-16))])
    ((List.range 16).map (readWord block))

def step (s : Digest) (k w : Nat) : Digest :=
  let t1 := word (s.h + big1 s.e + choose s.e s.f s.g + k + w)
  let t2 := word (big0 s.a + majority s.a s.b s.c)
  ⟨add t1 t2, s.a, s.b, s.c, add s.d t1, s.e, s.f, s.g⟩

def feedForward (x y : Digest) : Digest :=
  ⟨add x.a y.a, add x.b y.b, add x.c y.c, add x.d y.d,
   add x.e y.e, add x.f y.f, add x.g y.g, add x.h y.h⟩

def compress (rounds : Nat) (s : Digest) (block : Message) : Digest :=
  let w := schedule block
  let result := (List.range (min rounds 64)).foldl
    (fun st i => step st (getWord constants i) (getWord w i)) s
  feedForward s result

/-- FIPS 180-4 byte-oriented hash; rounds is changed only for reduced-round tests. -/
def hash (rounds : Nat) (m : Message) : Digest :=
  let p := pad m
  (List.range (p.length / 64)).foldl
    (fun s i => compress rounds s ((p.drop (64*i)).take 64)) initial

end Challenge
