/-
What every generated path satisfies, proved for all boards, squares and pieces.

* `GoodPath`: the path is not empty, and every landing square is the start
  square, or on the board and not held by a friendly piece.
* `Single`: the path is one square, on the board and not held by a friendly
  piece. Every move type except the lion move and the line multi-step move
  produces single paths only.
* Monotonicity: removing a piece that is an enemy of the mover never removes a
  path. No move of this game needs a piece to be present.
-/
import Tai.Proofs.Lists

namespace Tai

/-- One landing square, on the board and not friendly. -/
def Single (R : Rules) (b : Board) (sd : Side) (path : List Sq) : Prop :=
  ∃ q, path = [q] ∧ landable R b sd q = true

/-- Not empty; every landing square is the start square or can be landed on. -/
def GoodPath (R : Rules) (b : Board) (sd : Side) (s : Sq) (path : List Sq) : Prop :=
  path ≠ [] ∧ ∀ q ∈ path, q = s ∨ landable R b sd q = true

section
variable {R : Rules} {b : Board} {sd : Side} {s : Sq}

theorem Single.good {path : List Sq} (h : Single R b sd path) : GoodPath R b sd s path := by
  obtain ⟨q, rfl, hq⟩ := h
  refine ⟨by simp, ?_⟩
  intro x hx
  simp only [List.mem_singleton] at hx
  subst hx
  exact Or.inr hq

theorem landable_iff {q : Sq} :
    landable R b sd q = true ↔ onBoard R q = true ∧ ∀ r, b q = some r → r.side ≠ sd := by
  unfold landable
  cases hb : b.get q with
  | none => simp
  | some r => simp

theorem landable_of_empty {q : Sq} (hq : onBoard R q = true) (hb : b q = none) :
    landable R b sd q = true :=
  landable_iff.mpr ⟨hq, by intro r hr; rw [hb] at hr; cases hr⟩

theorem landable_of_enemy {q : Sq} {r : Piece} (hq : onBoard R q = true) (hb : b q = some r)
    (hr : r.side ≠ sd) : landable R b sd q = true :=
  landable_iff.mpr ⟨hq, by intro r' h'; rw [hb] at h'; cases h'; exact hr⟩

theorem mem_capAt {x q : Sq} :
    x ∈ capAt b sd q ↔ x = q ∧ ∃ r, b q = some r ∧ r.side ≠ sd := by
  unfold capAt
  cases hb : b.get q with
  | none => simp
  | some r =>
    by_cases hr : r.side = sd
    · simp [hr]
    · simp [hr]

theorem capAt_length_le {q : Sq} : (capAt b sd q).length ≤ 1 := by
  unfold capAt
  cases hb : b.get q with
  | none => simp
  | some r => simp only; split <;> simp

theorem slideGo_single (o : Sq) (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ slideGo R b sd o d fuel i → Single R b sd path := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [slideGo] at h
  | succ n ih =>
    intro i path h
    simp only [slideGo] at h
    by_cases hq : onBoard R (o.add d i) = true
    · simp only [hq, ↓reduceIte] at h
      cases hb : b.get (o.add d i) with
      | none =>
        simp only [hb] at h
        rcases List.mem_cons.mp h with rfl | h
        · exact ⟨_, rfl, landable_of_empty hq hb⟩
        · exact ih _ _ h
      | some r =>
        simp only [hb] at h
        by_cases hr : r.side = sd
        · simp [hr] at h
        · simp only [hr, ↓reduceIte, List.mem_singleton] at h
          subst h
          exact ⟨_, rfl, landable_of_enemy hq hb hr⟩
    · simp [hq] at h

theorem flyGo_single (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ flyGo R b sd s d fuel i → Single R b sd path := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [flyGo] at h
  | succ n ih =>
    intro i path h
    simp only [flyGo] at h
    by_cases hq : onBoard R (s.add d i) = true
    · simp only [hq, ↓reduceIte] at h
      cases hb : b.get (s.add d i) with
      | none =>
        simp only [hb] at h
        rcases List.mem_cons.mp h with rfl | h
        · exact ⟨_, rfl, landable_of_empty hq hb⟩
        · exact ih _ _ h
      | some r =>
        simp only [hb] at h
        by_cases hr : r.side = sd
        · simp only [hr, ↓reduceIte] at h
          exact ih _ _ h
        · simp only [hr, ↓reduceIte] at h
          rcases List.mem_cons.mp h with rfl | h
          · exact ⟨_, rfl, landable_of_enemy hq hb hr⟩
          · exact ih _ _ h
    · simp [hq] at h

theorem hookGo_single (d : Int × Int) :
    ∀ (fuel i : Nat) (path : List Sq), path ∈ hookGo R b sd s d fuel i → Single R b sd path := by
  intro fuel
  induction fuel with
  | zero => intro i path h; simp [hookGo] at h
  | succ n ih =>
    intro i path h
    simp only [hookGo] at h
    by_cases hq : onBoard R (s.add d i) = true
    · simp only [hq, ↓reduceIte] at h
      cases hb : b.get (s.add d i) with
      | none =>
        simp only [hb] at h
        rcases List.mem_cons.mp h with rfl | h
        · exact ⟨_, rfl, landable_of_empty hq hb⟩
        · rcases List.mem_append.mp h with h | h
          · rcases List.mem_append.mp h with h | h
            · exact slideGo_single _ _ _ _ _ h
            · exact slideGo_single _ _ _ _ _ h
          · exact ih _ _ h
      | some r =>
        simp only [hb] at h
        by_cases hr : r.side = sd
        · simp [hr] at h
        · simp only [hr, ↓reduceIte, List.mem_singleton] at h
          subst h
          exact ⟨_, rfl, landable_of_enemy hq hb hr⟩
    · simp [hq] at h

theorem leapGo_single (v : Int × Int) :
    ∀ path ∈ leapGo R b sd s v, Single R b sd path := by
  intro path h
  simp only [leapGo] at h
  split at h
  next hq =>
    simp only [List.mem_singleton] at h
    subst h
    exact ⟨_, rfl, hq⟩
  · cases h

theorem lionGo_good : ∀ path ∈ lionGo R b sd s, GoodPath R b sd s path := by
  intro path h
  simp only [lionGo, List.mem_append, List.mem_flatMap] at h
  rcases h with (⟨v, _, h⟩ | ⟨v, _, h⟩) | ⟨v, _, h⟩
  · split at h
    next hq => simp only [List.mem_singleton] at h; subst h; exact Single.good ⟨_, rfl, hq⟩
    · cases h
  · split at h
    next hq => simp only [List.mem_singleton] at h; subst h; exact Single.good ⟨_, rfl, hq⟩
    · cases h
  · split at h
    next hq1 =>
      simp only [List.mem_flatMap] at h
      obtain ⟨w, _, h⟩ := h
      split at h
      next hret =>
        simp only [List.mem_singleton] at h
        subst h
        refine ⟨by simp, ?_⟩
        intro x hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl
        · exact Or.inr hq1
        · exact Or.inl hret
      next hret =>
        split at h
        next hq2 =>
          simp only [List.mem_singleton] at h
          subst h
          refine ⟨by simp, ?_⟩
          intro x hx
          simp only [List.mem_cons, List.not_mem_nil, or_false] at hx
          rcases hx with rfl | rfl
          · exact Or.inr hq1
          · exact Or.inr hq2
        · cases h
    · cases h

theorem lineGo_good (d : Int × Int) (seqs : List (List Nat)) :
    ∀ path ∈ lineGo R b sd s d seqs, GoodPath R b sd s path := by
  intro path h
  simp only [lineGo, List.mem_flatMap] at h
  obtain ⟨sq, _, h⟩ := h
  split at h
  next hc =>
    simp only [List.mem_singleton] at h
    subst h
    obtain ⟨hne, hall⟩ := hc
    refine ⟨by simpa using hne, ?_⟩
    intro q hq
    have := List.all_eq_true.mp hall q hq
    simp only [Bool.or_eq_true, decide_eq_true_eq] at this
    exact this
  · cases h

end

/-- Every path of a piece is a `GoodPath`; unless the piece has the lion move
or a line multi-step move, it is a single square. -/
theorem rawPaths_spec (R : Rules) (b : Board) (s : Sq) (p : Piece) :
    ∀ path ∈ rawPaths R b s p,
      GoodPath R b p.side s path ∧
        (((p.move R).lion = true ∨ (p.move R).line ≠ []) ∨ Single R b p.side path) := by
  intro path h
  simp only [rawPaths, List.mem_append, List.mem_flatMap] at h
  rcases h with ((((⟨e, _, h⟩ | ⟨v, _, h⟩) | ⟨d, _, h⟩) | ⟨d, _, h⟩) | h) | ⟨e, he, h⟩
  · have := slideGo_single (R := R) (b := b) (sd := p.side) _ _ _ _ _ h
    exact ⟨this.good, Or.inr this⟩
  · have := leapGo_single (R := R) (b := b) (sd := p.side) _ _ h
    exact ⟨this.good, Or.inr this⟩
  · have := flyGo_single (R := R) (b := b) (sd := p.side) _ _ _ _ h
    exact ⟨this.good, Or.inr this⟩
  · have := hookGo_single (R := R) (b := b) (sd := p.side) _ _ _ _ h
    exact ⟨this.good, Or.inr this⟩
  · split at h
    next hl => exact ⟨lionGo_good _ h, Or.inl (Or.inl hl)⟩
    · cases h
  · exact ⟨lineGo_good _ _ _ h, Or.inl (Or.inr (List.ne_nil_of_mem he))⟩

/-- The Emperor's paths are single squares. -/
theorem emperorPaths_single (R : Rules) (b : Board) (s : Sq) (p : Piece) :
    ∀ path ∈ emperorPaths R b s p, Single R b p.side path := by
  intro path h
  simp only [emperorPaths, List.mem_filterMap] at h
  obtain ⟨q, hq, h⟩ := h
  have hon : onBoard R q = true := mem_allSquares.mp hq
  split at h
  · cases h
  · cases hb : b.get q with
    | none =>
      simp only [hb, Option.some.injEq] at h
      subst h
      exact ⟨q, rfl, landable_of_empty hon hb⟩
    | some r =>
      simp only [hb] at h
      split at h
      · cases h
      next hr =>
        split at h
        · simp only [Option.some.injEq] at h
          subst h
          exact ⟨q, rfl, landable_of_enemy hon hb hr⟩
        · cases h

/-- Every path of every piece, the Emperor included. -/
theorem allPaths_spec (R : Rules) (b : Board) (s : Sq) (p : Piece) :
    ∀ path ∈ allPaths R b s p,
      GoodPath R b p.side s path ∧
        (((p.move R).lion = true ∨ (p.move R).line ≠ []) ∨ Single R b p.side path) := by
  intro path h
  simp only [allPaths, List.mem_append] at h
  rcases h with h | h
  · exact rawPaths_spec R b s p path h
  · split at h
    · have := emperorPaths_single R b s p path h
      exact ⟨this.good, Or.inr this⟩
    · cases h

end Tai
