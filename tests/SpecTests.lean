import Challenge.Goal
open Challenge

-- Published SHA-256 vectors, full 64-round mode: empty, abc, and the
-- standard 56-byte test message (two padded blocks).
#guard hash 64 [] ==
  ⟨0xe3b0c442,0x98fc1c14,0x9afbf4c8,0x996fb924,
   0x27ae41e4,0x649b934c,0xa495991b,0x7852b855⟩
#guard hash 64 [97,98,99] ==
  ⟨0xba7816bf,0x8f01cfea,0x414140de,0x5dae2223,
   0xb00361a3,0x96177a9c,0xb410ff61,0xf20015ad⟩
#guard hash 64 ("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".toUTF8.data.toList.map UInt8.toNat) ==
  ⟨0x248d6a61,0xd20638b8,0xe5c02693,0x0c3e6039,
   0xa33ce459,0x64ff2167,0xf6ecedd4,0x19db06c1⟩

#guard (pad []).length == 64
#guard (pad (List.replicate 55 0)).length == 64
#guard (pad (List.replicate 56 0)).length == 128
#guard (pad (List.replicate 64 0)).length == 128
#guard !(decide (Breakthrough [] []))
#guard !(decide (Breakthrough [256] [0]))
#guard !(decide (Breakthrough [0] [1]))

-- Kernel reduction, not native_decide: concrete reduced-round digest.
set_option maxRecDepth 100000
set_option maxHeartbeats 0
theorem kernelCheck39 :
    hash 39 [0] =
    ⟨3517938727,872162837,1067026128,84285970,
     614098669,337078108,1558107400,2029741559⟩ := by decide
#print axioms kernelCheck39
