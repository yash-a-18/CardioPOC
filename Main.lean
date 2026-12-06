/-
  Main.lean
  The command line program that Python calls once per patient:
    cardiopoc <id> <restingBP> <cholesterol> <fastingBloodSugar> <restingECG>
  for example:
    cardiopoc 119250 94 229 0 1

  It prints one line: the fired rule names, "No risk rule fired",
  or "NEEDS HUMAN REVIEW: <reason>".

  Exit codes (the number the program hands back when it finishes):
    0 = rules were run, 1 = wrong number of arguments, 2 = needs human review.
-/
import CardioPOC

-- Try to read a whole number. If it is missing or not a number, explain which field.
-- "Except String Nat" means: either a good whole number, or an error message.
def readNat (field value : String) : Except String Nat :=
  match value.toNat? with
  | some n => .ok n
  | none   => .error s!"{field} is missing or unreadable (got \"{value}\")"

-- Turn the 5 words into a Patient, or explain why we cannot.
-- Each "←" means: unwrap the number, or stop right here with the error message.
def parsePatient (pid bp chol sugar ecg : String) : Except String Patient := do
  let b ← readNat "resting blood pressure" bp
  let c ← readNat "cholesterol" chol
  let s ← readNat "fasting blood sugar" sugar
  let e ← readNat "resting ECG" ecg
  return { id := pid, restingBP := b, cholesterol := c, fastingBloodSugar := s, restingECG := e }

-- "args" is the list of words after the program name, like sys.argv[1:] in Python.
def main (args : List String) : IO UInt32 := do
  match args with
  | [pid, bp, chol, sugar, ecg] =>
    match parsePatient pid bp chol sugar ecg with
    | .error reason =>
      -- A value could not even be read: a human must look at it.
      IO.println s!"NEEDS HUMAN REVIEW: {reason}"
      return 2
    | .ok p =>
      -- The values were read: run the input checks and the rules (Rules.lean).
      let result := evaluate p
      IO.println result.toText
      return (if result.isReview then 2 else 0)
  | _ =>
    IO.eprintln "Usage: cardiopoc <id> <restingBP> <cholesterol> <fastingBloodSugar> <restingECG>"
    return 1
