/-
General theorems about the rules: they hold for every board size, both
promotion tables, every board and every legal move (no enumeration of positions
is involved).

The only inputs taken from the data are three facts about the 93 codes
(`royal_promote`, `dv_not_royal`, `ds_not_royal`), each checked by kernel
evaluation (`decide`).
-/
import Tai.Proofs.Generators
import Tai.Start

namespace Tai

/-! ## Facts about the data used below (checked by `decide`) -/

/-- A royal that can promote would still be a royal afterwards. (No royal can
promote under either table, so this holds vacuously; it is stated in the form
the proofs need.) -/
theorem royal_promote : ∀ c : Code,
    c.info.royal = true → (c.info.promo.isSome = true ∨ c.info.promoEn.isSome = true) →
      c.info.royalPromoted = true := by
  decide +kernel

/-- Neither `DV` nor `+DV` is a royal. -/
theorem dv_not_royal : (Code.info Gen.codeDV).royal = false ∧ (Code.info Gen.codeDV).royalPromoted = false := by
  decide +kernel

/-- Neither `DS` nor `+DS` is a royal. -/
theorem ds_not_royal : (Code.info Gen.codeDS).royal = false ∧ (Code.info Gen.codeDS).royalPromoted = false := by
  decide +kernel

/-! ## The piece after a move (spec §4, §5.6) -/

theorem canPromote_promo {R : Rules} {p : Piece} (h : p.canPromote R = true) :
    p.code.info.promo.isSome = true ∨ p.code.info.promoEn.isSome = true := by
  unfold Piece.canPromote Code.promo at h
  simp only [Bool.and_eq_true] at h
  split at h
  · exact Or.inr h.2
  · exact Or.inl h.2

theorem Piece.promote_royal {R : Rules} {p : Piece} (h : p.royal = true) (hc : p.canPromote R = true) :
    p.promote.royal = true := by
  have hpr := canPromote_promo hc
  unfold Piece.canPromote at hc
  simp only [Bool.and_eq_true, Bool.not_eq_true'] at hc
  unfold Piece.royal at h
  simp only [hc.1, Bool.false_eq_true, ↓reduceIte] at h
  simp only [Piece.royal, Piece.promote, ↓reduceIte]
  exact royal_promote p.code h hpr

/-- A promoted piece cannot promote (spec §4 "One promotion only"). -/
theorem promote_once (R : Rules) (p : Piece) : p.promote.canPromote R = false := by
  simp [Piece.canPromote, Piece.promote]

theorem promoted_cannot_promote {R : Rules} {p : Piece} (h : p.promoted = true) :
    p.canPromote R = false := by
  simp [Piece.canPromote, h]

theorem promoted'_side (R : Rules) (p : Piece) : (p.promoted' R).side = p.side := by
  unfold Piece.promoted'
  split <;> rfl

theorem promoted'_code (R : Rules) (p : Piece) : (p.promoted' R).code = p.code := by
  unfold Piece.promoted'
  split <;> rfl

theorem promoted'_canPromote (R : Rules) (p : Piece) : (p.promoted' R).canPromote R = false := by
  unfold Piece.promoted'
  split
  · exact promote_once R p
  next h => simpa using h

/-- The three things that can happen to the moving piece (spec §4, §5.6): it
stays as it is, it promotes, or it becomes `+DV` or `+DS`. -/
theorem outcome_cases (R : Rules) (p : Piece) (vs : List Piece) :
    outcome R p vs = p ∨ outcome R p vs = p.promoted' R
      ∨ (p.exempt R = false ∧ (outcome R p vs = ⟨p.side, Gen.codeDV, true⟩ ∨ outcome R p vs = ⟨p.side, Gen.codeDS, true⟩)) := by
  unfold outcome
  split
  · exact Or.inl rfl
  · split
    · exact Or.inr (Or.inl rfl)
    next hex =>
      split
      next c hc =>
        obtain ⟨v, _, hv⟩ := List.exists_of_findSome?_eq_some hc
        unfold convTarget at hv
        refine Or.inr (Or.inr ⟨by simpa using hex, ?_⟩)
        split at hv
        · cases hv; exact Or.inl rfl
        · split at hv
          · cases hv; exact Or.inr rfl
          · cases hv
      · exact Or.inr (Or.inl rfl)

/-- A move without a capture changes nothing (spec §4). -/
theorem outcome_nil (R : Rules) (p : Piece) : outcome R p [] = p := rfl

theorem outcome_side (R : Rules) (p : Piece) (vs : List Piece) : (outcome R p vs).side = p.side := by
  rcases outcome_cases R p vs with h | h | ⟨_, h | h⟩ <;> rw [h]
  exact promoted'_side R p

/-- Spec §9.3 "Promotion stops after one step": after a move that captured, the
piece cannot promote, whatever happened to it. Promotion is by capture only, so
no piece promotes twice. -/
theorem outcome_cannot_promote (R : Rules) (p : Piece) {vs : List Piece} (h : vs ≠ []) :
    (outcome R p vs).canPromote R = false := by
  unfold outcome
  have : vs.isEmpty = false := by cases vs <;> simp_all
  simp only [this, Bool.false_eq_true, ↓reduceIte]
  split
  · exact promoted'_canPromote R p
  · split
    · simp [Piece.canPromote]
    · exact promoted'_canPromote R p

/-- §5.6: a royal stays as it is. -/
theorem outcome_royal (R : Rules) {p : Piece} (vs : List Piece) (h : p.royal = true) :
    (outcome R p vs).royal = true := by
  unfold outcome
  split
  · exact h
  · have hex : p.exempt R = true := by simp [Piece.exempt, h]
    simp only [hex, ↓reduceIte]
    unfold Piece.promoted'
    split
    next hc => exact Piece.promote_royal h hc
    · exact h

/-- A piece of `sd` whose code is royal either unpromoted or promoted: `EM`,
`CP`, `DE`. -/
def potRoyal (sd : Side) (p : Piece) : Bool :=
  decide (p.side = sd) && (p.code.info.royal || p.code.info.royalPromoted)

/-- No move turns a piece that is not `EM`, `CP` or `DE` into one of them:
promotion keeps the code, and conversion gives `DV` or `DS`. -/
theorem potRoyal_outcome (R : Rules) (sd : Side) (p : Piece) (vs : List Piece)
    (h : potRoyal sd (outcome R p vs) = true) : potRoyal sd p = true := by
  rcases outcome_cases R p vs with e | e | ⟨_, e | e⟩
  · rw [e] at h; exact h
  · rw [e] at h
    unfold potRoyal at h ⊢
    rw [promoted'_side, promoted'_code] at h
    exact h
  · rw [e] at h
    simp [potRoyal, dv_not_royal.1, dv_not_royal.2] at h
  · rw [e] at h
    simp [potRoyal, ds_not_royal.1, ds_not_royal.2] at h

/-! ## Structure of legal moves -/

theorem mkMove_src (R : Rules) (b : Board) (s : Sq) (p : Piece) (path : List Sq) :
    (mkMove R b s p path).src = s := rfl

theorem mkMove_path (R : Rules) (b : Board) (s : Sq) (p : Piece) (path : List Sq) :
    (mkMove R b s p path).path = path := rfl

theorem mem_capsOf {b : Board} {sd : Side} {path : List Sq} {x : Sq} :
    x ∈ capsOf b sd path ↔ x ∈ path ∧ ∃ r, b x = some r ∧ r.side ≠ sd := by
  unfold capsOf
  rw [mem_dedup, List.mem_flatMap]
  constructor
  · rintro ⟨q, hq, hx⟩
    obtain ⟨rfl, h⟩ := mem_capAt.mp hx
    exact ⟨hq, h⟩
  · rintro ⟨hx, h⟩
    exact ⟨x, hx, mem_capAt.mpr ⟨rfl, h⟩⟩

/-- What is known about a legal move `m`: the piece `p` of the side to move
stands on a square `s` of the board, `path` is one of its paths, and `m` is
the move that `mkMove` derives from them. -/
structure LegalInfo (R : Rules) (pos : Position) (m : GMove) (s : Sq) (p : Piece) (path : List Sq) : Prop where
  onBoard : s ∈ allSquares R
  piece : pos.board s = some p
  side : p.side = pos.turn
  mem : path ∈ allPaths R pos.board s p
  eq : m = mkMove R pos.board s p path

theorem legal_info {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMovesRaw R pos) :
    ∃ s p path, LegalInfo R pos m s p path := by
  simp only [legalMovesRaw, List.mem_flatMap] at h
  obtain ⟨s, hs, h⟩ := h
  cases hb : pos.board.get s with
  | none => simp [hb] at h
  | some p =>
    simp only [hb] at h
    by_cases hside : p.side = pos.turn
    · simp only [hside, ↓reduceIte, pieceMoves, List.mem_map, List.mem_filter] at h
      obtain ⟨path, ⟨hpath, _⟩, rfl⟩ := h
      exact ⟨s, p, path, ⟨hs, hb, hside, hpath, rfl⟩⟩
    · simp [hside] at h

/-! ## The move notation determines the result (spec §9.3) -/

/-- Two valid moves of one position with the same start square and the same
landing squares are the same move: same captures, same piece afterwards, same
`+`. So a move string `<from><landing squares…>` has one result, by whatever
symbol of the move table it was generated: a slide and a leap to the same
square (`L* ; L!2` of the Great dragon), a hook move by two paths, the lion
move and the line multi-step move of the Furious fiend. -/
theorem notation_determines_move {R : Rules} {pos : Position} {m₁ m₂ : GMove}
    (h₁ : m₁ ∈ legalMovesRaw R pos) (h₂ : m₂ ∈ legalMovesRaw R pos)
    (hsrc : m₁.src = m₂.src) (hpath : m₁.path = m₂.path) : m₁ = m₂ := by
  obtain ⟨s₁, p₁, path₁, i₁⟩ := legal_info h₁
  obtain ⟨s₂, p₂, path₂, i₂⟩ := legal_info h₂
  have e₁ := i₁.eq
  have e₂ := i₂.eq
  subst e₁ e₂
  simp only [mkMove_src, mkMove_path] at hsrc hpath
  subst hsrc hpath
  have : p₁ = p₂ := by
    have := i₁.piece
    rw [i₂.piece] at this
    exact (Option.some.inj this).symm
  subst this
  rfl

/-! ## The board after a move -/

theorem dest_mem_path {m : GMove} (h : m.path ≠ []) : m.dest ∈ m.path := by
  unfold GMove.dest
  cases hp : m.path with
  | nil => exact absurd hp h
  | cons a as => simp [List.getLastD]

theorem applyMove_get (b : Board) (m : GMove) (q : Sq) :
    (applyMove b m) q =
      if q = m.dest then some m.after
      else if q = m.src then none
      else if q ∈ m.captured then none
      else b q := rfl

/-- Facts about a legal move in the form the game-level proofs use. -/
structure MoveFacts (R : Rules) (pos : Position) (m : GMove) (p : Piece) : Prop where
  onBoard : m.src ∈ allSquares R
  piece : pos.board m.src = some p
  side : p.side = pos.turn
  ne : m.path ≠ []
  /-- every landing square is the start square, or on the board and not friendly -/
  land : ∀ q ∈ m.path, q = m.src ∨ (Tai.onBoard R q = true ∧ ∀ r, pos.board q = some r → r.side ≠ pos.turn)
  /-- exactly the enemy pieces on the landing squares are captured -/
  cap : ∀ q, q ∈ m.captured ↔ q ∈ m.path ∧ ∃ r, pos.board q = some r ∧ r.side ≠ pos.turn
  /-- the piece after the move -/
  after : ∃ vs, m.after = outcome R p vs
  /-- without the lion move and the line multi-step move: one landing -/
  single : ((p.move R).lion = true ∨ (p.move R).line ≠ []) ∨ m.path.length = 1

theorem move_facts {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMovesRaw R pos) :
    ∃ p, MoveFacts R pos m p := by
  obtain ⟨s, p, path, info⟩ := legal_info h
  have e := info.eq
  subst e
  obtain ⟨⟨hne, hland⟩, hsingle⟩ := allPaths_spec R pos.board s p path info.mem
  refine ⟨p, ⟨info.onBoard, info.piece, info.side, hne, ?_, ?_, ⟨_, rfl⟩, ?_⟩⟩
  · intro q hq
    rcases hland q hq with h1 | h1
    · exact Or.inl h1
    · rw [← info.side]
      exact Or.inr (landable_iff.mp h1)
  · intro q
    rw [← info.side]
    exact mem_capsOf
  · rcases hsingle with h1 | ⟨q, hq, _⟩
    · exact Or.inl h1
    · exact Or.inr (by simp [mkMove_path, hq])

/-! ## Only the lion move and the line multi-step move capture more than one piece (spec §6) -/

/-- A legal move by a piece that has neither the lion move nor a line
multi-step move captures at most one piece. -/
theorem at_most_one_captured {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos) {p : Piece} (hp : pos.board m.src = some p)
    (hl : (p.move R).lion = false) (hline : (p.move R).line = []) : m.captured.length ≤ 1 := by
  obtain ⟨s, p', path, info⟩ := legal_info h
  have e := info.eq
  subst e
  have : p' = p := by
    have := info.piece
    simp only [mkMove_src] at hp
    rw [hp] at this
    exact (Option.some.inj this).symm
  subst this
  obtain ⟨_, hsingle⟩ := allPaths_spec R pos.board s p' path info.mem
  rcases hsingle with (h1 | h1) | ⟨q, rfl, _⟩
  · rw [hl] at h1; cases h1
  · exact absurd hline h1
  · show (capsOf pos.board p'.side [q]).length ≤ 1
    unfold capsOf
    have h1 := dedup_length_le ([q].flatMap (capAt pos.board p'.side))
    have h2 : ([q].flatMap (capAt pos.board p'.side)).length ≤ 1 := by
      simp only [List.flatMap_cons, List.flatMap_nil, List.append_nil]
      exact capAt_length_le
    omega

/-! ## The mover keeps its royals -/

/-- No legal move captures a piece of the side that makes it. -/
theorem own_piece_never_captured {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos) {q : Sq} {r : Piece} (hq : q ∈ m.captured)
    (hr : pos.board q = some r) : r.side ≠ pos.turn := by
  obtain ⟨p, f⟩ := move_facts h
  obtain ⟨_, r', hr', hside⟩ := (f.cap q).mp hq
  rw [hr] at hr'
  cases hr'
  exact hside

/-- If the side to move has a royal, it still has one after any legal move:
a player cannot lose a royal by a move of its own. -/
theorem mover_keeps_a_royal {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos) {q : Sq} {r : Piece} (hq : q ∈ allSquares R)
    (hr : pos.board q = some r) (hs : r.side = pos.turn) (hroyal : r.royal = true) :
    ∃ q' r', q' ∈ allSquares R ∧ (applyMove pos.board m) q' = some r' ∧ r'.side = pos.turn
      ∧ r'.royal = true := by
  obtain ⟨p, f⟩ := move_facts h
  by_cases hqs : q = m.src
  · -- the royal itself moves
    subst hqs
    have : p = r := by
      have := f.piece
      rw [hr] at this
      exact (Option.some.inj this).symm
    subst this
    have hdest : m.dest ∈ allSquares R := by
      rcases f.land m.dest (dest_mem_path f.ne) with h1 | ⟨h1, _⟩
      · rw [h1]; exact hq
      · exact mem_allSquares.mpr h1
    obtain ⟨vs, hvs⟩ := f.after
    refine ⟨m.dest, m.after, hdest, ?_, ?_, ?_⟩
    · rw [applyMove_get]; simp
    · rw [hvs, outcome_side]; exact hs
    · rw [hvs]; exact outcome_royal R vs hroyal
  · -- another piece moves: the royal stays where it is
    refine ⟨q, r, hq, ?_, hs, hroyal⟩
    rw [applyMove_get]
    have hnd : q ≠ m.dest := by
      intro e
      rcases f.land m.dest (dest_mem_path f.ne) with h1 | ⟨_, h2⟩
      · exact hqs (e.trans h1)
      · exact h2 r (e ▸ hr) hs
    have hnc : q ∉ m.captured := fun hc => own_piece_never_captured h hc hr hs
    simp only [hnd, hqs, hnc, ↓reduceIte]
    exact hr

/-! ## A side whose royals are all captured was in check (spec §6, §9.3) -/

theorem mem_royalSquares {R : Rules} {b : Board} {x : Side} {q : Sq} :
    q ∈ b.royalSquares R x ↔
      q ∈ allSquares R ∧ ∃ r, b q = some r ∧ r.side = x ∧ r.royal = true := by
  unfold Board.royalSquares
  rw [List.mem_filter]
  cases hb : b.get q with
  | none => simp
  | some r => simp

theorem royalCount_eq_zero {R : Rules} {b : Board} {x : Side} :
    b.royalCount R x = 0 ↔ ∀ q ∈ allSquares R, ∀ r, b q = some r → r.side = x → r.royal = false := by
  unfold Board.royalCount Board.count
  rw [List.countP_eq_zero]
  constructor
  · intro h q hq r hr hs
    have := h q hq
    have hr' : b.get q = some r := hr
    simp only [hr', Bool.and_eq_true, decide_eq_true_eq, not_and, Bool.not_eq_true] at this
    exact this hs
  · intro h q hq
    cases hb : b.get q with
    | none => simp
    | some r =>
      simp only [Bool.and_eq_true, decide_eq_true_eq, not_and, Bool.not_eq_true]
      exact h q hq r hb

/-- A side that has a royal before its own move has one after it. So a game
that ends by capture ends with exactly one side at 0 royals: the side that did
not make the last move. -/
theorem mover_royalCount_ne_zero {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos) (h1 : pos.board.royalCount R pos.turn ≠ 0) :
    (applyMove pos.board m).royalCount R pos.turn ≠ 0 := by
  intro h0
  rw [royalCount_eq_zero] at h0
  have hex : ∃ q, q ∈ allSquares R ∧ ∃ r, pos.board q = some r ∧ r.side = pos.turn ∧ r.royal = true := by
    apply Classical.byContradiction
    intro hne
    apply h1
    rw [royalCount_eq_zero]
    intro q hq r hr hs
    cases hroy : r.royal with
    | false => rfl
    | true => exact absurd ⟨q, hq, r, hr, hs, hroy⟩ hne
  obtain ⟨q, hq, r, hr, hs, hroy⟩ := hex
  obtain ⟨q', r', hq', hr', hs', hroy'⟩ := mover_keeps_a_royal h hq hr hs hroy
  have := h0 q' hq' r' hr' hs'
  rw [hroy'] at this
  cases this

/-- If a legal move leaves the opponent without royals, the opponent was in
check before it: the move itself is "a next single move that captures all of
that side's royals". (For a multi-landing move this uses the rule that the move
stops at the capture of the last royal; the sequence actually played is then
itself a legal move, see `Checks/Properties.lean` for the closure of the
landing sequences under truncation.) -/
theorem loser_was_in_check {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos)
    (h1 : pos.board.royalCount R pos.turn.opp ≠ 0)
    (h0 : (applyMove pos.board m).royalCount R pos.turn.opp = 0) :
    inCheck R pos.board pos.turn.opp = true := by
  obtain ⟨p, f⟩ := move_facts h
  unfold inCheck
  simp only [Side.opp_opp, Bool.and_eq_true, Bool.not_eq_true', List.any_eq_true, List.all_eq_true]
  constructor
  · -- the opponent has a royal
    cases hrs : pos.board.royalSquares R pos.turn.opp with
    | cons a as => rfl
    | nil =>
      exfalso
      apply h1
      rw [royalCount_eq_zero]
      intro q hq r hr hs
      cases hroyal : r.royal with
      | false => rfl
      | true =>
        have : q ∈ pos.board.royalSquares R pos.turn.opp :=
          mem_royalSquares.mpr ⟨hq, r, hr, hs, hroyal⟩
        rw [hrs] at this
        cases this
  · refine ⟨m, h, ?_⟩
    intro q hq
    obtain ⟨hqb, r, hr, hs, hroyal⟩ := mem_royalSquares.mp hq
    have hside : r.side ≠ pos.turn := by rw [hs]; exact Side.opp_ne _
    rw [List.contains_iff_mem]
    apply Classical.byContradiction
    intro hnc
    -- `q` is not the start square (that holds the mover's own piece)
    have hqs : q ≠ m.src := by
      intro e
      have := f.piece
      rw [← e, hr] at this
      cases this
      exact hside f.side
    -- `q` is not the destination: landing on an enemy piece captures it
    have hnd : q ≠ m.dest := by
      intro e
      exact hnc ((f.cap q).mpr ⟨e ▸ dest_mem_path f.ne, r, hr, hside⟩)
    have hafter : (applyMove pos.board m) q = some r := by
      rw [applyMove_get]
      simp only [hnd, hqs, hnc, ↓reduceIte]
      exact hr
    have := royalCount_eq_zero.mp h0 q hqb r hafter hs
    rw [hroyal] at this
    cases this

/-! ## At most three royals per side (spec §6, §9.3)

A royal is `EM`, `CP` or `+DE`: its *code* is one of `EM`, `CP`, `DE`.
Pieces are never created; promotion keeps the code, and conversion (§5.6)
gives the code `DV` or `DS` and never applies to a piece with one of the three
codes. So the number of pieces of a side with one of these codes cannot grow. -/

theorem royalCount_le_pot (R : Rules) (b : Board) (sd : Side) :
    b.royalCount R sd ≤ b.count R (potRoyal sd) := by
  unfold Board.royalCount Board.count
  apply List.countP_mono_left
  intro q _ h
  cases hb : b.get q with
  | none => simp [hb] at h
  | some r =>
    simp only [hb, Bool.and_eq_true, decide_eq_true_eq] at h ⊢
    unfold potRoyal
    unfold Piece.royal at h
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.or_eq_true]
    refine ⟨h.1, ?_⟩
    have h2 := h.2
    split at h2
    · exact Or.inr h2
    · exact Or.inl h2

/-- A legal move does not increase the number of potential royals of either side. -/
theorem count_pot_le {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMovesRaw R pos)
    (sd : Side) :
    (applyMove pos.board m).count R (potRoyal sd) ≤ pos.board.count R (potRoyal sd) := by
  obtain ⟨p, f⟩ := move_facts h
  have hget := applyMove_get pos.board m
  have hpiece : pos.board.get m.src = some p := f.piece
  obtain ⟨vs, hvs⟩ := f.after
  have hp' : potRoyal sd m.after = true → potRoyal sd p = true := by
    rw [hvs]; exact potRoyal_outcome R sd p vs
  -- away from the destination, the new board only loses pieces
  have hrest : ∀ x, x ≠ m.dest →
      (match (applyMove pos.board m).get x with
        | some r => potRoyal sd r
        | none => false) = true →
      (match pos.board.get x with
        | some r => potRoyal sd r
        | none => false) = true := by
    intro x hx hq
    have e := hget x
    simp only [hx, ↓reduceIte] at e
    by_cases h1 : x = m.src
    · simp only [h1, ↓reduceIte] at e
      rw [h1, e] at hq
      cases hq
    · by_cases h2 : x ∈ m.captured
      · simp only [h1, h2, ↓reduceIte] at e
        rw [e] at hq
        cases hq
      · simp only [h1, h2, ↓reduceIte] at e
        rw [e] at hq
        exact hq
  unfold Board.count
  by_cases hcase : m.dest = m.src ∨ potRoyal sd p = false
  · apply List.countP_mono_left
    intro x _ hq
    by_cases hx : x = m.dest
    · have e := hget x
      simp only [hx, ↓reduceIte] at e
      rw [hx, e] at hq
      have hq' := hp' hq
      rcases hcase with hd | hf
      · rw [hx, hd, hpiece]; exact hq'
      · rw [hf] at hq'; cases hq'
    · exact hrest x hx hq
  · have hne : m.dest ≠ m.src := fun e => hcase (Or.inl e)
    have hpot : potRoyal sd p = true := by
      cases hv : potRoyal sd p with
      | true => rfl
      | false => exact absurd (Or.inr hv) hcase
    refine countP_le_of_swap (a := m.src) (c := m.dest) (nodup_allSquares R) f.onBoard ?_ ?_ ?_
    · simp only [hpiece]; exact hpot
    · have e := hget m.src
      have hne' : ¬ m.src = m.dest := fun e' => hne e'.symm
      simp only [hne', ↓reduceIte] at e
      have e2 : (applyMove pos.board m).get m.src = none := e
      simp only [e2]
    · intro x _ hx hq
      exact hrest x hx hq

/-- Positions reachable from `start` by legal moves. (The relation does not
stop at the end of the game, so it contains every position of every game.) -/
inductive Reachable (R : Rules) (start : Position) : Position → Prop where
  | start : Reachable R start start
  | step {pos : Position} {m : GMove} :
      Reachable R start pos → m ∈ legalMovesRaw R pos →
      Reachable R start ⟨applyMove pos.board m, pos.turn.opp⟩

/-- In every reachable position, a side has no more royals than it had
potential royals at the start. -/
theorem reachable_royals_le {R : Rules} {start pos : Position} (h : Reachable R start pos)
    (sd : Side) : pos.board.royalCount R sd ≤ start.board.count R (potRoyal sd) := by
  have key : pos.board.count R (potRoyal sd) ≤ start.board.count R (potRoyal sd) := by
    induction h with
    | start => exact Nat.le_refl _
    | step _ hm ih => exact Nat.le_trans (count_pot_le hm sd) ih
  exact Nat.le_trans (royalCount_le_pot R pos.board sd) key

/-! ## A side with an Emperor always has a move (spec §5.5 rule 1, §6 "No legal move") -/

/-- If the side to move has an Emperor and some square of the board is empty,
it has a legal move. So "no legal move" can only happen to a side whose
Emperor has been captured. -/
theorem emperor_has_move {R : Rules} {pos : Position} {s q : Sq} {p : Piece}
    (hs : s ∈ allSquares R) (hp : pos.board s = some p) (hside : p.side = pos.turn)
    (he : p.isEmperor R = true) (hq : q ∈ allSquares R) (hempty : pos.board q = none) :
    legalMovesRaw R pos ≠ [] := by
  have hne : q ≠ s := by
    intro e
    rw [e, hp] at hempty
    cases hempty
  have hpath : [q] ∈ allPaths R pos.board s p := by
    simp only [allPaths, he, ↓reduceIte, List.mem_append]
    refine Or.inr ?_
    simp only [emperorPaths, List.mem_filterMap]
    have hempty' : pos.board.get q = none := hempty
    exact ⟨q, hq, by simp [hne, hempty']⟩
  have hmem : mkMove R pos.board s p [q] ∈ legalMovesRaw R pos := by
    simp only [legalMovesRaw, List.mem_flatMap]
    refine ⟨s, hs, ?_⟩
    have hp' : pos.board.get s = some p := hp
    simp only [hp', hside, ↓reduceIte, pieceMoves, List.mem_map, List.mem_filter]
    refine ⟨[q], ⟨hpath, ?_⟩, rfl⟩
    simp [cutShort, properPrefixes]
  exact List.ne_nil_of_mem hmem

end Tai
