/-
  Rules.lean
  The rule book for CardioPOC: what a patient looks like, the input checks,
  the blood pressure categories, and the risk factor rules.

  These are RISK FACTOR rules, not diagnoses. A fired rule means "this patient
  has a known risk factor", not "this patient has heart disease".
  Every cutoff comes from a clinical guideline or from the dataset's codebook,
  never from tuning on the data. See README.md for the sources.
-/

-- A Patient holds only the columns our rules use. The CSV has more columns
-- (age, slope, chest pain, ...) but we left those out on purpose (see README).
-- "Nat" means a whole number 0, 1, 2, ... (it can never be negative).
structure Patient where
  id                : String  -- patientid from the CSV
  restingBP         : Nat     -- resting blood pressure, mmHg (CSV: restingBP)
  cholesterol       : Nat     -- serum cholesterol, mg/dL (CSV: serumcholestrol)
  fastingBloodSugar : Nat     -- 1 = fasting sugar above 120 mg/dL, 0 = not (CSV: fastingbloodsugar)
  restingECG        : Nat     -- 0 = normal, 1 = ST-T abnormality, 2 = LV hypertrophy (CSV: restingrelectro)
  deriving Repr               -- lets Lean print a Patient for us

/-! ## Input checks: send odd data to a human instead of guessing -/

-- "Option String" means: either "some message" or "none" (like Python's None).
-- none = the data looks fine; some msg = a person must look at this patient.
-- The checks run top to bottom, and the first problem found is reported.
def inputProblem (p : Patient) : Option String :=
  -- Blood pressure outside the codebook range (94 to 200 mmHg), for example a 0
  -- from a data entry error. Without this check, 0 would be called "Normal".
  if p.restingBP < 94 || p.restingBP > 200 then
    some s!"resting blood pressure {p.restingBP} is outside the codebook range 94 to 200"
  else if p.cholesterol == 0 then
    some "cholesterol is 0 (probably not measured)"
  else if p.cholesterol < 126 || p.cholesterol > 564 then
    some s!"cholesterol {p.cholesterol} is outside the codebook range 126 to 564"
  else if p.fastingBloodSugar > 1 then
    some s!"fasting blood sugar code {p.fastingBloodSugar} is not 0 or 1"
  else if p.restingECG > 2 then
    some s!"resting ECG code {p.restingECG} is not 0, 1 or 2"
  else
    none

/-! ## Blood pressure categories (ACC/AHA 2017 guideline)

  The guideline's table, one line per category, each written as a range.
  The dataset has one blood pressure number per patient (resting, in mmHg),
  so we use it alone. The guideline also uses the lower (diastolic) number,
  which this dataset does not have.
-/
def bpNormal   (bp : Nat) : Bool := bp < 120                -- Normal: below 120
def bpElevated (bp : Nat) : Bool := 120 ≤ bp && bp < 130    -- Elevated: 120 to 129
def bpStage1   (bp : Nat) : Bool := 130 ≤ bp && bp < 140    -- Stage 1 hypertension: 130 to 139
def bpStage2   (bp : Nat) : Bool := 140 ≤ bp                -- Stage 2 hypertension: 140 or more

-- All 4 categories with their names, from lowest to highest.
-- "String × (Nat → Bool)" means a pair: a name, and the check for that range.
def bpCategories : List (String × (Nat → Bool)) := [
  ("Normal blood pressure",   bpNormal),
  ("Elevated blood pressure", bpElevated),
  ("Stage 1 hypertension",    bpStage1),
  ("Stage 2 hypertension",    bpStage2) ]

-- The names of every category whose range contains this blood pressure.
-- A theorem (Theorems.lean) proves this list ALWAYS has exactly one name:
-- no blood pressure falls in a gap, and none falls in two categories.
def bpCategoryOf (bp : Nat) : List String :=
  (bpCategories.filter (fun c => c.2 bp)).map (fun c => c.1)

/-! ## The risk factor rules. Each one answers true or false. -/

-- R1a Stage 1 hypertension: 130 to 139 mmHg (ACC/AHA 2017).
def stage1Hypertension (p : Patient) : Bool :=
  bpStage1 p.restingBP

-- R1b Stage 2 hypertension: 140 mmHg or more (ACC/AHA 2017).
def stage2Hypertension (p : Patient) : Bool :=
  bpStage2 p.restingBP

-- R2 High cholesterol: 240 mg/dL or more (NCEP ATP III, "high").
def highCholesterol (p : Patient) : Bool :=
  p.cholesterol ≥ 240

-- R3 High fasting blood sugar: the dataset's code 1 means above 120 mg/dL.
def highFastingSugar (p : Patient) : Bool :=
  p.fastingBloodSugar == 1

-- R4 Abnormal resting ECG: code 1 (ST-T abnormality) or 2 (LV hypertrophy).
-- "||" means "or".
def abnormalECG (p : Patient) : Bool :=
  p.restingECG == 1 || p.restingECG == 2

/-! ## Putting the rules together -/

-- A Rule bundles a human readable name with the check it performs.
structure Rule where
  name  : String
  check : Patient → Bool

-- The full rule book. To add a rule, add one line here.
def allRules : List Rule := [
  { name := "Stage 1 hypertension",     check := stage1Hypertension },
  { name := "Stage 2 hypertension",     check := stage2Hypertension },
  { name := "High cholesterol",         check := highCholesterol },
  { name := "High fasting blood sugar", check := highFastingSugar },
  { name := "Abnormal resting ECG",     check := abnormalECG }
]

-- The answer for one patient is one of two kinds:
--   needsReview: the input checks found a problem, so no rule was run
--   fired:       the data was fine, and here are the names of the rules that fired
-- "inductive" defines a type with a fixed set of kinds, like an enum in Python.
inductive Result where
  | needsReview (reason : String)
  | fired (rules : List String)
  deriving Repr

-- The whole decision for one patient: check the input first, then run the rules.
def evaluate (p : Patient) : Result :=
  match inputProblem p with
  | some reason => .needsReview reason                -- odd data: hand it to a human
  | none =>
    let fired := allRules.filter (fun r => r.check p) -- keep the rules that said true
    .fired (fired.map (fun r => r.name))              -- report their names

-- true if this Result sends the patient to a human. Used by the theorems.
def Result.isReview : Result → Bool
  | .needsReview _ => true
  | .fired _       => false

-- Turns a Result into the text a doctor reads.
def Result.toText : Result → String
  | .needsReview reason => s!"NEEDS HUMAN REVIEW: {reason}"
  | .fired []           => "No risk rule fired"
  | .fired names        => String.intercalate "; " names
