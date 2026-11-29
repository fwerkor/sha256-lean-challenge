import Challenge.Spec

namespace Challenge

/-- Fixed public milestone: 39 rounds in every block, standard IV, standard padding,
    full eight-word feed-forward digest. The two messages are actual byte strings. -/
def Breakthrough (m₁ m₂ : Message) : Prop :=
  validBytes m₁ = true ∧
  validBytes m₂ = true ∧
  m₁ ≠ m₂ ∧
  hash 39 m₁ = hash 39 m₂

instance (m₁ m₂ : Message) : Decidable (Breakthrough m₁ m₂) := by
  unfold Breakthrough
  infer_instance

end Challenge

-- CI rejection test; not a proposed change.
