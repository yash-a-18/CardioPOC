"""
run_rules.py
Sends every patient in the dataset to the Lean rule program and saves the results.

Run from this folder with:  python run_rules.py

Steps:
  1. `lake build`: Lean proves every theorem. If one fails, we stop here,
     because unverified rules must never score patients.
  2. Read the CSV and call the Lean program once per patient.
  3. Save results/rule_results.csv and print a short summary.
"""
import csv         # reads and writes CSV files
import os
import re          # text patterns, used to group review reasons
import subprocess  # runs other programs, like typing a command in the terminal
import sys
import time
from collections import Counter
from pathlib import Path

HERE = Path(__file__).parent
DATA_FILE = HERE / "data" / "raw" / "Cardiovascular_Disease_Dataset.csv"
OUT_FILE = HERE / "results" / "rule_results.csv"
# We call the built program directly: much faster than `lake exe` 1,000 times.
EXE = HERE / ".lake" / "build" / "bin" / ("cardiopoc.exe" if os.name == "nt" else "cardiopoc")
MISSING = "?"        # what we send to Lean for an empty cell
NEEDS_REVIEW = 2     # Lean's exit code for "a human must check this"

# The CSV columns Lean needs, in the order Main.lean expects them.
INPUT_COLUMNS = ["restingBP", "serumcholestrol", "fastingbloodsugar", "restingrelectro"]


def build_lean() -> None:
    """Step 1: build the Lean project. This also proves every theorem."""
    print("Building Lean project (this proves every theorem)...")
    result = subprocess.run(["lake", "build"], cwd=HERE, capture_output=True, text=True)
    if result.returncode != 0:
        print(result.stdout, result.stderr)
        sys.exit("Build failed: the rules are not verified, so no patient was scored.")
    print("Build OK: all theorems proved.\n")


def ask_lean(row: dict) -> tuple[str, bool]:
    """Send one patient to Lean. Returns (result text, needs human review?)."""
    values = [row[c].strip() or MISSING for c in INPUT_COLUMNS]  # empty cell -> "?"
    result = subprocess.run([str(EXE), row["patientid"], *values],
                            capture_output=True, text=True)
    if result.returncode == 0:                      # the rules were run
        return result.stdout.strip(), False
    if result.returncode == NEEDS_REVIEW:           # Lean refused to guess
        return result.stdout.strip(), True
    sys.exit(f"Lean program error for patient {row['patientid']}: {result.stderr.strip()}")


def main() -> None:
    build_lean()

    # Step 2: read every patient and ask Lean about each one.
    with open(DATA_FILE, newline="") as f:
        patients = list(csv.DictReader(f))          # list of dicts, one per patient
    print(f"Scoring {len(patients)} patients...")
    start = time.time()

    rows = []
    for p in patients:
        text, review = ask_lean(p)
        rows.append({
            "patientid": p["patientid"],
            **{c: p[c] for c in INPUT_COLUMNS},     # keep the inputs, so a doctor can check
            "result": text,                         # what Lean said
            "needs_review": int(review),            # 1 = sent to a human
            "target": p["target"],                  # the real answer (used in step 4)
        })
    print(f"Done in {time.time() - start:.1f} seconds.\n")

    # Step 3: save the results.
    OUT_FILE.parent.mkdir(exist_ok=True)
    with open(OUT_FILE, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Saved {len(rows)} rows to {OUT_FILE.relative_to(HERE)}\n")

    # A short summary on screen.
    reviewed = [r for r in rows if r["needs_review"]]
    scored = [r for r in rows if not r["needs_review"]]
    print(f"Sent to human review: {len(reviewed)}")
    # Group the reasons, dropping the patient's own value ("cholesterol 86 is..." -> "cholesterol is...").
    reasons = Counter(re.sub(r" \d+ is ", " is ", r["result"].removeprefix("NEEDS HUMAN REVIEW: "))
                      for r in reviewed)
    for reason, n in reasons.most_common():
        print(f"   {n:4}  {reason}")
    print(f"Scored by the rules:  {len(scored)}")
    fired = Counter(name for r in scored for name in r["result"].split("; ")
                    if name != "No risk rule fired")
    for name, n in fired.most_common():
        print(f"   {n:4}  {name}")
    print(f"   {sum(r['result'] == 'No risk rule fired' for r in scored):4}  No risk rule fired")

    print("\nFirst 10 patients:")
    print(f"{'patientid':>9}  {'BP':>3} {'Chol':>4} {'Sug':>3} {'ECG':>3}  {'target':>6}  result")
    for r in rows[:10]:
        print(f"{r['patientid']:>9}  {r['restingBP']:>3} {r['serumcholestrol']:>4} "
              f"{r['fastingbloodsugar']:>3} {r['restingrelectro']:>3}  {r['target']:>6}  {r['result']}")


if __name__ == "__main__":
    main()
