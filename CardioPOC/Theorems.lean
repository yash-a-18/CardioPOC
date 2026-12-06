/-
  Theorems.lean
  Claims about our rules that Lean must prove before the project is allowed to build.
  If any claim is false, `lake build` fails, and the rules cannot be used.

  There are two kinds:
  1. EXAMPLES: one specific made up patient (like a unit test). Proved with `decide`,
     which means "just compute it and check".
  2. GENERAL PROPERTIES: true for EVERY possible patient. A test can never check
     every patient, but a proof can. These need a real (short) proof.
-/
import CardioPOC.Rules

/-! ## 1. Examples: the borders sit exactly where the guidelines say -/

-- A made up patient with healthy values. "{ base with ... }" below means:
-- copy this patient, but change the listed fields.
def base : Patient :=
  { id := "TEST", restingBP := 120, cholesterol := 180, fastingBloodSugar := 0, restingECG := 0 }

-- The blood pressure borders sit exactly where ACC/AHA 2017 puts them:
-- 129 is not stage 1 but 130 is; 139 is stage 1 (not stage 2), and 140 is stage 2.
-- "∧" means "and": every part must be true.
theorem bp_borders :
    stage1Hypertension { base with restingBP := 129 } = false ∧
    stage1Hypertension { base with restingBP := 130 } = true ∧
    stage1Hypertension { base with restingBP := 139 } = true ∧
    stage2Hypertension { base with restingBP := 139 } = false ∧
    stage2Hypertension { base with restingBP := 140 } = true := by
  decide

-- A few blood pressures and the category name a doctor would see.
-- "⟨rfl, rfl, ...⟩" means: check each part by computing it.
theorem bp_category_examples :
    bpCategoryOf 119 = ["Normal blood pressure"] ∧
    bpCategoryOf 125 = ["Elevated blood pressure"] ∧
    bpCategoryOf 139 = ["Stage 1 hypertension"] ∧
    bpCategoryOf 200 = ["Stage 2 hypertension"] :=
  ⟨rfl, rfl, rfl, rfl⟩

-- Cholesterol 239 does NOT fire the rule, and 240 DOES.
theorem cholesterol_border :
    highCholesterol { base with cholesterol := 239 } = false ∧
    highCholesterol { base with cholesterol := 240 } = true := by
  decide

/-! ## 2. General properties: true for every possible patient -/

-- In plain English: "EVERY possible blood pressure falls into exactly one
-- ACC/AHA category." So there is no gap (a number with no category) and no
-- overlap (a number with two categories). This is a mistake that is easy to
-- make when ranges are typed by hand or written by an AI, for example
-- "stage 2 is 139 or more", which puts 139 in two categories.
theorem every_bp_has_exactly_one_category (bp : Nat) :
    (bpCategoryOf bp).length = 1 := by
  -- Step 1: unfold the categories into plain "if ... then ... else" arithmetic.
  simp only [bpCategoryOf, bpCategories, List.filter_cons, List.filter_nil,
             bpNormal, bpElevated, bpStage1, bpStage2, Bool.and_eq_true, decide_eq_true_eq]
  -- Step 2: split every "if" into its two cases (yes / no).
  repeat' split
  -- Step 3: in each case, count the names. omega throws out impossible cases
  -- (like "below 120" and "140 or more" at the same time).
  all_goals (simp <;> omega)

-- In plain English: "For ANY two patients p and q, if the stage 2 rule fires
-- for p, and q's blood pressure is at least as high as p's, then the rule also
-- fires for q." In short: raising blood pressure can never switch the rule off.
--
-- How to read the statement:
--   (p q : Patient)                        for any two patients p and q
--   (fires : stage2Hypertension p = true)  assume the rule fires for p
--   (higher : p.restingBP ≤ q.restingBP)   assume q's blood pressure is at least p's
--   : stage2Hypertension q = true          then the rule fires for q
theorem stage2_never_switches_off (p q : Patient)
    (fires : stage2Hypertension p = true)
    (higher : p.restingBP ≤ q.restingBP) :
    stage2Hypertension q = true := by
  -- Step 1: unfold the rule, turning "true/false" into plain arithmetic facts.
  simp only [stage2Hypertension, bpStage2, decide_eq_true_eq] at *
  -- Step 2: omega solves whole number arithmetic: 140 ≤ a and a ≤ b, so 140 ≤ b.
  omega

-- The same idea for "any hypertension" (stage 1 OR stage 2): once a patient has
-- hypertension, a higher blood pressure never makes it disappear. (Stage 1 on its
-- own DOES switch off above 139, but only because stage 2 takes over.)
-- "||" means "or".
theorem hypertension_never_switches_off (p q : Patient)
    (fires : (stage1Hypertension p || stage2Hypertension p) = true)
    (higher : p.restingBP ≤ q.restingBP) :
    (stage1Hypertension q || stage2Hypertension q) = true := by
  simp only [stage1Hypertension, stage2Hypertension, bpStage1, bpStage2,
             Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at *
  omega

-- The same safety property for cholesterol.
theorem cholesterol_never_switches_off (p q : Patient)
    (fires : highCholesterol p = true)
    (higher : p.cholesterol ≤ q.cholesterol) :
    highCholesterol q = true := by
  simp only [highCholesterol, decide_eq_true_eq] at *
  omega

-- In plain English: "For ANY patient whose cholesterol is 0, the system sends
-- them to human review." So no rule is ever run on a missing cholesterol value,
-- whatever the patient's other numbers are.
theorem zero_cholesterol_always_reviewed (p : Patient)
    (missing : p.cholesterol = 0) :
    (evaluate p).isReview = true := by
  -- Unfold evaluate and the input checks, and use the fact that cholesterol is 0.
  -- The blood pressure check runs first, so split into two cases:
  -- blood pressure out of range (review) or in range (then cholesterol 0 means review).
  by_cases bp : p.restingBP < 94 ∨ 200 < p.restingBP <;>
    simp [evaluate, inputProblem, missing, bp, Result.isReview]

-- The blood pressure range check sits exactly at the codebook borders:
-- 93 and 201 go to review; 94 and 200 do not.
theorem bp_range_border :
    (evaluate { base with restingBP := 93 }).isReview = true ∧
    (evaluate { base with restingBP := 94 }).isReview = false ∧
    (evaluate { base with restingBP := 200 }).isReview = false ∧
    (evaluate { base with restingBP := 201 }).isReview = true := by
  decide

-- In plain English: "For ANY patient whose blood pressure is below 94 or above 200,
-- the system sends them to human review." So an impossible value like 0 is never
-- quietly called "Normal blood pressure".
-- "∨" means "or".
theorem bp_out_of_range_always_reviewed (p : Patient)
    (outside : p.restingBP < 94 ∨ p.restingBP > 200) :
    (evaluate p).isReview = true := by
  -- Two cases: too low, or too high. In each, the first input check is true.
  rcases outside with low | high
  · simp [evaluate, inputProblem, low, Result.isReview]
  · simp [evaluate, inputProblem, high, Result.isReview]
