/-
The Emperor's test (spec §5.5) against Shogitter's (spec §8.2), in general.

Spec §9.3: "The test after the move is at least as strict as the test before
the move: there is no position in which the Emperor may capture under 5.5 but
not under Shogitter's rule."

The two tests ask the same question of two boards that differ in one square:
the Emperor's start square, occupied in Shogitter's test and empty in the test
of §5.5. The proof is that taking a piece off the board never takes a move
away from another piece: no move of this game needs a piece to be present
(there is no move that must jump exactly one piece, for instance). So every
attacker of the test before the move is an attacker of the test after it.
-/
import Tai.Proofs.Theorems

namespace Tai

theorem Board.set_get (b : Board) (x : Sq) (v : Option Piece) (q : Sq) :
    (b.set x v).get q = if q = x then v else b.get q := rfl

section Mono
variable {R : Rules} {b : Board} {sd : Side} {s x : Sq}

theorem landable_mono {q : Sq} (h : landable R b sd q = true) :
    landable R (b.set x none) sd q = true := by
  rw [landable_iff] at h ⊢
  refine ⟨h.1, ?_⟩
  intro r hr
  have hr' : (b.set x none).get q = some r := hr
  rw [Board.set_get] at hr'
  split at hr'
  · cases hr'
  · exact h.2 r hr'

theorem slideGo_mono (o : Sq) (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ slideGo R b sd o d fuel i →
      path ∈ slideGo R (b.set x none) sd o d fuel i := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [slideGo] at h
  | succ n ih =>
    intro i path h
    simp only [slideGo] at h ⊢
    by_cases hq : onBoard R (o.add d i) = true
    · simp only [hq, ↓reduceIte] at h ⊢
      by_cases hqx : o.add d i = x
      · -- the emptied square: the slide now passes it
        simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (o.add d i) with
        | none =>
          simp only [hb] at h
          rcases List.mem_cons.mp h with rfl | h
          · rw [hqx]; exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (ih _ _ h)
        | some r =>
          simp only [hb] at h
          by_cases hr : r.side = sd
          · simp [hr] at h
          · simp only [hr, ↓reduceIte, List.mem_singleton] at h
            subst h
            rw [hqx]; exact List.mem_cons_self
      · simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (o.add d i) with
        | none =>
          simp only [hb] at h ⊢
          rcases List.mem_cons.mp h with rfl | h
          · exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (ih _ _ h)
        | some r =>
          simp only [hb] at h ⊢
          exact h
    · simp [hq] at h

theorem flyGo_mono (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ flyGo R b sd s d fuel i →
      path ∈ flyGo R (b.set x none) sd s d fuel i := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [flyGo] at h
  | succ n ih =>
    intro i path h
    simp only [flyGo] at h ⊢
    by_cases hq : onBoard R (s.add d i) = true
    · simp only [hq, ↓reduceIte] at h ⊢
      by_cases hqx : s.add d i = x
      · simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (s.add d i) with
        | none =>
          simp only [hb] at h
          rcases List.mem_cons.mp h with rfl | h
          · rw [hqx]; exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (ih _ _ h)
        | some r =>
          simp only [hb] at h
          by_cases hr : r.side = sd
          · simp only [hr, ↓reduceIte] at h
            exact List.mem_cons_of_mem _ (ih _ _ h)
          · simp only [hr, ↓reduceIte] at h
            rcases List.mem_cons.mp h with rfl | h
            · rw [hqx]; exact List.mem_cons_self
            · exact List.mem_cons_of_mem _ (ih _ _ h)
      · simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (s.add d i) with
        | none =>
          simp only [hb] at h ⊢
          rcases List.mem_cons.mp h with rfl | h
          · exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (ih _ _ h)
        | some r =>
          simp only [hb] at h ⊢
          by_cases hr : r.side = sd
          · simp only [hr, ↓reduceIte] at h ⊢
            exact ih _ _ h
          · simp only [hr, ↓reduceIte] at h ⊢
            rcases List.mem_cons.mp h with rfl | h
            · exact List.mem_cons_self
            · exact List.mem_cons_of_mem _ (ih _ _ h)
    · simp [hq] at h

theorem hookGo_mono (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ hookGo R b sd s d fuel i →
      path ∈ hookGo R (b.set x none) sd s d fuel i := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [hookGo] at h
  | succ n ih =>
    intro i path h
    simp only [hookGo] at h ⊢
    -- what the piece may do from an empty square of the first leg, on the two boards
    have legs : ∀ {path : List Sq},
        path ∈ slideGo R b sd (s.add d i) (-d.2, d.1) R.size 1
            ++ slideGo R b sd (s.add d i) (d.2, -d.1) R.size 1 ++ hookGo R b sd s d n (i + 1) →
        path ∈ slideGo R (b.set x none) sd (s.add d i) (-d.2, d.1) R.size 1
            ++ slideGo R (b.set x none) sd (s.add d i) (d.2, -d.1) R.size 1
            ++ hookGo R (b.set x none) sd s d n (i + 1) := by
      intro path h
      rcases List.mem_append.mp h with h | h
      · rcases List.mem_append.mp h with h | h
        · exact List.mem_append_left _ (List.mem_append_left _ (slideGo_mono _ _ _ _ _ h))
        · exact List.mem_append_left _ (List.mem_append_right _ (slideGo_mono _ _ _ _ _ h))
      · exact List.mem_append_right _ (ih _ _ h)
    by_cases hq : onBoard R (s.add d i) = true
    · simp only [hq, ↓reduceIte] at h ⊢
      by_cases hqx : s.add d i = x
      · simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (s.add d i) with
        | none =>
          simp only [hb] at h
          rcases List.mem_cons.mp h with rfl | h
          · rw [hqx]; exact List.mem_cons_self
          · have l := legs h
            rw [hqx] at l
            exact List.mem_cons_of_mem _ l
        | some r =>
          simp only [hb] at h
          by_cases hr : r.side = sd
          · simp [hr] at h
          · simp only [hr, ↓reduceIte, List.mem_singleton] at h
            subst h
            rw [hqx]; exact List.mem_cons_self
      · simp only [Board.set_get, hqx, ↓reduceIte]
        cases hb : b.get (s.add d i) with
        | none =>
          simp only [hb] at h ⊢
          rcases List.mem_cons.mp h with rfl | h
          · exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (legs h)
        | some r =>
          simp only [hb] at h ⊢
          exact h
    · simp [hq] at h

theorem leapGo_mono (v : Int × Int) :
    ∀ path ∈ leapGo R b sd s v, path ∈ leapGo R (b.set x none) sd s v := by
  intro path h
  simp only [leapGo] at h ⊢
  split at h
  next hq => simp only [landable_mono hq, ↓reduceIte]; exact h
  · cases h

theorem lionGo_mono : ∀ path ∈ lionGo R b sd s, path ∈ lionGo R (b.set x none) sd s := by
  intro path h
  simp only [lionGo, List.mem_append, List.mem_flatMap] at h ⊢
  rcases h with (⟨v, hv, h⟩ | ⟨v, hv, h⟩) | ⟨v, hv, h⟩
  · split at h
    next hq => exact Or.inl (Or.inl ⟨v, hv, by simp only [landable_mono hq, ↓reduceIte]; exact h⟩)
    · cases h
  · split at h
    next hq => exact Or.inl (Or.inr ⟨v, hv, by simp only [landable_mono hq, ↓reduceIte]; exact h⟩)
    · cases h
  · split at h
    next hq1 =>
      simp only [List.mem_flatMap] at h
      obtain ⟨w, hw, h⟩ := h
      refine Or.inr ⟨v, hv, ?_⟩
      simp only [landable_mono hq1, ↓reduceIte, List.mem_flatMap]
      refine ⟨w, hw, ?_⟩
      split at h
      next hret => simp only [hret, ↓reduceIte]; simpa [hret] using h
      next hret =>
        split at h
        next hq2 => simp only [hret, ↓reduceIte, landable_mono hq2]; exact h
        · cases h
    · cases h

theorem lineGo_mono (d : Int × Int) (seqs : List (List Nat)) :
    ∀ path ∈ lineGo R b sd s d seqs, path ∈ lineGo R (b.set x none) sd s d seqs := by
  intro path h
  simp only [lineGo, List.mem_flatMap] at h ⊢
  obtain ⟨sq, hsq, h⟩ := h
  refine ⟨sq, hsq, ?_⟩
  split at h
  next hc =>
    have hc' : sq ≠ [] ∧ ((sq.map fun (n : Nat) => s.add d (n : Int)).all
        (fun q => decide (q = s) || landable R (b.set x none) sd q)) = true := by
      refine ⟨hc.1, ?_⟩
      rw [List.all_eq_true]
      intro q hq
      have := List.all_eq_true.mp hc.2 q hq
      simp only [Bool.or_eq_true, decide_eq_true_eq] at this ⊢
      rcases this with h1 | h1
      · exact Or.inl h1
      · exact Or.inr (landable_mono h1)
    split
    · exact h
    next hn => exact absurd hc' hn
  · cases h

end Mono

/-- Taking a piece off the board never takes a path away from another piece. -/
theorem rawPaths_mono (R : Rules) (b : Board) (x s : Sq) (p : Piece) :
    ∀ path ∈ rawPaths R b s p, path ∈ rawPaths R (b.set x none) s p := by
  intro path h
  simp only [rawPaths, List.mem_append, List.mem_flatMap] at h ⊢
  rcases h with ((((⟨e, he, h⟩ | ⟨v, hv, h⟩) | ⟨d, hd, h⟩) | ⟨d, hd, h⟩) | h) | ⟨e, he, h⟩
  · exact Or.inl (Or.inl (Or.inl (Or.inl (Or.inl ⟨e, he, slideGo_mono _ _ _ _ _ h⟩))))
  · exact Or.inl (Or.inl (Or.inl (Or.inl (Or.inr ⟨v, hv, leapGo_mono _ _ h⟩))))
  · exact Or.inl (Or.inl (Or.inl (Or.inr ⟨d, hd, flyGo_mono _ _ _ _ h⟩)))
  · exact Or.inl (Or.inl (Or.inr ⟨d, hd, hookGo_mono _ _ _ _ h⟩))
  · refine Or.inl (Or.inr ?_)
    split at h
    next hl => simp only [hl, ↓reduceIte]; exact lionGo_mono _ h
    · cases h
  · exact Or.inr ⟨e, he, lineGo_mono _ _ _ h⟩

/-- If a square is attacked, it is still attacked after a piece that is not
one of the attacking side has been taken off the board. -/
theorem attacked_mono {R : Rules} {b : Board} {x q : Sq} {att : Side}
    (hx : ∀ r, b x = some r → r.side ≠ att) (h : attacked R b att q = true) :
    attacked R (b.set x none) att q = true := by
  unfold attacked at h ⊢
  rw [List.any_eq_true] at h ⊢
  obtain ⟨⟨t, e⟩, hmem, h⟩ := h
  simp only [Bool.and_eq_true, decide_eq_true_eq, List.any_eq_true] at h
  obtain ⟨⟨hside, hemp⟩, path, hpath, hq⟩ := h
  obtain ⟨ht, hbt⟩ := mem_pieces.mp hmem
  have htx : t ≠ x := by
    intro e'
    rw [e'] at hbt
    exact hx e hbt hside
  refine ⟨(t, e), mem_pieces.mpr ⟨ht, ?_⟩, ?_⟩
  · show (b.set x none).get t = some e
    rw [Board.set_get]
    simp only [htx, ↓reduceIte]
    exact hbt
  · simp only [Bool.and_eq_true, decide_eq_true_eq, List.any_eq_true]
    exact ⟨⟨hside, hemp⟩, path, rawPaths_mono R b x t e path hpath, hq⟩

/-- **Spec §9.3.** The test after the move is at least as strict as the test
before the move: whenever the Emperor on `s` may capture on `q` under §5.5, it
may capture there under Shogitter's rule. (The converse fails: the example of
§5.5, `Checks/Emperor.lean`.) -/
theorem emperor_after_implies_before {R : Rules} {b : Board} {s q : Sq} {p : Piece}
    (hs : b s = some p) (hq : q ≠ s) (h : emperorMayCapture R b s p q = true) :
    emperorMayCaptureBefore R b p q = true := by
  unfold emperorMayCapture at h
  unfold emperorMayCaptureBefore
  cases hatt : attacked R (b.set q (some p)) p.side.opp q with
  | false => rfl
  | true =>
    exfalso
    have hboard : emperorTestBoard b s q p = (b.set q (some p)).set s none := by
      apply Board.ext'
      intro z
      show ((b.set s none).set q (some p)).get z = ((b.set q (some p)).set s none).get z
      simp only [Board.set_get]
      by_cases hzq : z = q
      · have : ¬ z = s := fun e => hq (hzq ▸ e)
        simp [hzq, hq]
      · simp [hzq]
    have hx : ∀ r, (b.set q (some p)) s = some r → r.side ≠ p.side.opp := by
      intro r hr
      have hr' : (b.set q (some p)).get s = some r := hr
      rw [Board.set_get] at hr'
      have hsq : ¬ s = q := fun e => hq e.symm
      simp only [hsq, ↓reduceIte] at hr'
      have : b.get s = some p := hs
      rw [this] at hr'
      cases hr'
      exact (Side.opp_ne p.side).symm
    have := attacked_mono hx hatt
    rw [← hboard] at this
    rw [this] at h
    cases h

end Tai
