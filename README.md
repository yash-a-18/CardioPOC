# CardioPOC

The next step after BloodWorkPOC: the same idea (human readable Lean rules, and
a list of which rule "fired" for each patient), now on a real public dataset of
1,000 patients with a known answer for each one (heart disease present or absent).
Because every patient has a real answer, we can measure how often each rule agrees.

> **Status:** all 5 planned steps are done: the rules with input checks (step 1),
> the theorems (step 2), the run on all 1,000 patients (step 3), the evaluation
> notebook (step 4), and `RULES.md` for clinician review (step 5). The blood
> pressure rule follows the ACC/AHA 2017 stages. **Next: a clinician reviews `RULES.md`.**

> **Clinicians:** start with [`RULES.md`](RULES.md). It explains every rule in plain
> words, with its source and a short review form. No code knowledge is needed.

## The everyday analogy: an airport security check

* **The CSV file is the line of travellers.** Each traveller is one patient.
* **`run_rules.py` is the staff member** who sends each traveller through the
  scanner, one at a time, and writes down the result.
* **The Lean rule program is the scanner.** It has a short list of named alarms
  (high blood pressure, high cholesterol, ...) and reports exactly which ones went off.
* **The input checks are the "bag needs a manual check" tray.** If something looks
  wrong (a cholesterol of 0), the scanner does not guess; a person looks at it.
* **The theorems are the scanner's safety certificate.** Before the scanner is
  allowed to run (before the project builds), Lean proves it behaves sensibly for
  *every* possible traveller, not just a few test cases.
* **The real `target` column is what was actually in the bag.** Comparing alarms
  with reality tells us how good each alarm is.

## The workflow

```
  BUILD TIME (once, whenever the rules change)

  +----------------------+        +----------------------+
  | Rules.lean           |        | Theorems.lean        |
  | risk factor rules    |------->| examples (139 vs 140)|
  | + input checks       |        | + general properties |
  +----------------------+        |   ("never switches   |
                                  |    off")             |
                                  +----------+-----------+
                                             |
                                             v
                                  +----------------------+
                                  | lake build           |
                                  | Lean must prove      |---- any theorem fails ---> fix the rule;
                                  | every theorem        |                            nothing is built
                                  +----------+-----------+
                                             | all proved
                                             v
                                  verified rule program


  RUN TIME (every time we score patients)

  data/raw/Cardiovascular_Disease_Dataset.csv   (1,000 patients)
             |
             v
  run_rules.py  ------ one patient at a time ------>  verified rule program
                                                               |
                                 +-----------------------------+---------------------------+
                                 |                                                         |
                       input check fails                                       input check passes
             (BP outside 94-200, cholesterol 0                                              |
              or outside 126-564, bad sugar/ECG)                                            v
                                 |                                       run the rules:
                                 v                                         R1 restingBP 130-139 / >= 140
                    NEEDS HUMAN REVIEW: <reason>                           R2 cholesterol >= 240
                                 |                                         R3 fasting sugar = 1
                                 |                                         R4 resting ECG = 1 or 2
                                 |                                                         |
                                 |                                                         v
                                 |                                  names of the rules that fired,
                                 |                                  or "No risk rule fired"
                                 |                                                         |
                                 +-----------------------------+---------------------------+
                                                               v
                                   results/rule_results.csv  (id, result, real target)
                                                               |
                                                               v
                                   notebooks/02_rule_evaluation.ipynb
                                   - when a rule fires, how often is there really disease?
                                   - of all patients with disease, how many did it catch?
                                   - is the rule set better than 55.1% ("always say disease")?
```

## Where this fits in the bigger research plan

```
  NOW (this project)                         LATER

  rules written by hand        --->  baseline to compare against
  from clinical guidelines                      ^
                                                |
                               LLM writes the rules (pathway 1)
                               --> same lake build, same theorems,
                                   same scoring on the same patients
                               --> clinician reviews the rules
                                                |
                                                v
                               move from this practice dataset to MIMIC
```

## The rules

These are **risk factor rules, not diagnoses**. A fired rule means "this patient
has a known risk factor", not "this patient has heart disease". Cutoffs come from
clinical guidelines, not from tuning on this data.

| # | Rule | Fires when | Source of the cutoff |
|---|---|---|---|
| R1a | Stage 1 hypertension | `restingBP` is 130 to 139 mmHg | ACC/AHA 2017 blood pressure guideline |
| R1b | Stage 2 hypertension | `restingBP` is 140 mmHg or more | ACC/AHA 2017 blood pressure guideline |
| R2 | High cholesterol | `serumcholestrol` is 240 mg/dL or more | NCEP ATP III, "high" total cholesterol |
| R3 | High fasting blood sugar | `fastingbloodsugar` = 1 | Defined by the dataset (above 120 mg/dL; note the ADA diabetes cutoff is 126) |
| R4 | Abnormal resting ECG | `restingrelectro` is 1 or 2 | Defined by the dataset (ST-T abnormality or LV hypertrophy) |

**Where the cutoffs come from.** The dataset's codebook gives only the column meanings
and ranges; it does not recommend any guideline. We chose widely used guidelines:

* **Blood pressure: ACC/AHA 2017** (Whelton et al., *Guideline for the Prevention,
  Detection, Evaluation, and Management of High Blood Pressure in Adults*). It sorts
  blood pressure into 4 categories: normal (below 120), elevated (120 to 129), stage 1
  hypertension (130 to 139) and stage 2 hypertension (140 or more). The dataset has only
  one blood pressure number, so the lower (diastolic) number in the guideline is not used.
  The European guideline (ESC/ESH 2018) disagrees about 130 to 139, which it calls "high
  normal", not hypertension. Both agree that 140 or more is hypertension.
* **Cholesterol: NCEP ATP III** (US National Cholesterol Education Program, Adult
  Treatment Panel III, 2001). Total cholesterol below 200 is "desirable", 200 to 239
  "borderline high", and 240 or more "high".
* **Fasting sugar and ECG** use the codes the dataset already provides, so their cutoffs
  were set by whoever prepared the data.

Columns left out on purpose: `slope` (separates the groups almost perfectly and
has an unexplained code 0), `chestpain` (pattern opposite to clinical expectation,
needs a clinician first), `noofmajorvessels` (comes from imaging that is close to a
diagnosis itself), and `age`, `gender`, `exerciseangia` (almost no link in this data).
See `notebooks/01_eda.ipynb` for the evidence.

## Human review instead of guessing

Lean checks only the columns the rules use, before any rule runs.

| Problem | Patients today | Result |
|---|---|---|
| Blood pressure outside the codebook range 94 to 200 (for example a 0 typed by mistake) | 0 | NEEDS HUMAN REVIEW |
| Cholesterol = 0 (almost certainly "not measured") | 53 | NEEDS HUMAN REVIEW |
| Cholesterol outside the codebook range 126 to 564 | 12 | NEEDS HUMAN REVIEW |
| `fastingbloodsugar` not 0 or 1, `restingrelectro` not 0, 1 or 2 | 0 | NEEDS HUMAN REVIEW (safety net) |

## The theorems

A theorem is a claim about the rules that Lean must prove, or the project will not
build. There are two kinds:

| Theorem | Kind | In plain English |
|---|---|---|
| `bp_borders` | example | 129 is not stage 1 but 130 is; 139 is stage 1 (not stage 2), and 140 is stage 2. |
| `bp_category_examples` | example | 119 is "Normal", 125 "Elevated", 139 "Stage 1", 200 "Stage 2". |
| `cholesterol_border` | example | Cholesterol 239 does not fire the rule; 240 does. |
| `every_bp_has_exactly_one_category` | general | **Every** possible blood pressure falls into exactly one ACC/AHA category: no gaps, no overlaps. So the two hypertension rules can never fire together. |
| `stage2_never_switches_off` | general | For **every** pair of patients: if stage 2 fires for one, it also fires for anyone with a higher blood pressure. |
| `hypertension_never_switches_off` | general | The same for "any hypertension" (stage 1 or 2). |
| `cholesterol_never_switches_off` | general | The same, for cholesterol. |
| `zero_cholesterol_always_reviewed` | general | For **every** patient with cholesterol 0, the system asks for human review. No rule ever runs on that missing value. |
| `bp_range_border` | example | Blood pressure 93 and 201 go to review; 94 and 200 do not. |
| `bp_out_of_range_always_reviewed` | general | For **every** patient with blood pressure below 94 or above 200, the system asks for human review, so a 0 is never called "Normal". |

An example is like a unit test: it checks one made up patient. A general property
covers every possible patient, which no amount of testing can do.

**What the general properties catch.** Two mistakes we tried on purpose:

* Someone (or an LLM) writes the stage 2 rule as "140 to 180 mmHg". It compiles, and it
  even passes the border example (140 fires). But the "never switches off" theorem fails,
  and Lean shows the counterexample: a patient at 181 or more does not fire the rule.
* Someone writes stage 2 as "139 or more". Now 139 is in stage 1 **and** stage 2.
  `every_bp_has_exactly_one_category` fails, and the build stops.

In both cases the clinically wrong rule can never be used.

**What they do not catch.** The properties prove the rules behave *sensibly*, not that
140 is the *right* number. A rule using 150 would pass them too. Choosing the right
cutoff (and the right guideline) is still the clinician's job.

## How good are the rules? (results of step 4)

Lean proves the rules do **what they say**. The evaluation notebook measures something
different: how much each risk factor tells us about the real disease label. The 65
patients sent to review are not scored (all 65 had disease, a sign the missing values in
this dataset are not random). For the other 935 patients, the baseline is **55.1%**: if
we always said "disease", we would be right 55.1% of the time.

| Rule | Fires for | Precision (when it fires, % with disease) | Sensitivity (% of disease caught) | Specificity (% of healthy left alone) |
|---|---|---|---|---|
| Stage 1 hypertension | 150 | 40.0% | 11.7% | 78.6% |
| Stage 2 hypertension | 529 | 75.8% | 77.9% | 69.5% |
| High cholesterol | 734 | 58.9% | 83.9% | 28.1% |
| High fasting blood sugar | 293 | 80.9% | 46.0% | 86.7% |
| Abnormal resting ECG | 499 | 71.1% | 68.9% | 65.7% |
| **Any rule fired** | 887 | 57.7% | 99.4% | 10.7% |

In plain words:

* **The ACC/AHA blood pressure categories form a clean staircase**: 16.5% disease with
  normal blood pressure, 24.2% elevated, 40.0% stage 1, 75.8% stage 2. Stage 1 is below
  the 55.1% baseline only because the baseline is pulled up by stage 2 patients; it still
  has more than twice the disease rate of normal blood pressure.
* **Fasting sugar and stage 2 hypertension are the most informative rules.** Cholesterol
  barely beats the baseline (most patients in this dataset are above 240).
* **Together, the rules are a safety net, not a filter**: they catch 512 of 515 disease
  patients, but also flag 375 of 420 healthy ones.
* **Counting risk factors works much better** (hypertension, cholesterol, sugar, ECG):
  6.2% disease with 0, 18.5% with 1, 43.1% with 2, 77.0% with 3, 88.9% with all 4.
  Turning this into a rule needs a cutoff chosen by a clinician or guideline, not by
  looking at these answers.
* **Every mistake is explainable.** The notebook lists the 3 missed disease patients and
  the 16 healthy patients with all 4 risk factors, so a doctor can check them. Before the
  stages were added, a patient with blood pressure 139 was missed; now Lean reports
  "Stage 1 hypertension" for them.

## Files

| File | Status | What it does |
|---|---|---|
| `data/raw/Cardiovascular_Disease_Dataset.csv` | done | The original data, unchanged. 1,000 patients, 14 columns. |
| `data/raw/Cardiovascular_Disease_Dataset_Description.pdf` | done | The codebook: what each column and code means. |
| `data/raw/SOURCE.md` | done | Citation, license and checksums. |
| `notebooks/01_eda.ipynb` | done | First look at the data: balance, data quality problems, surprising patterns. |
| `requirements.txt` | done | Python libraries the notebooks need. |
| `CardioPOC/Rules.lean` | done | The `Patient` record, the input checks, the ACC/AHA blood pressure categories, the 5 rules, and `evaluate`, which returns either "needs human review" or the names of the fired rules. |
| `CardioPOC.lean`, `lakefile.toml`, `lean-toolchain` | done | Lean project setup: what to build, and which Lean version (4.35.0). |
| `CardioPOC/Theorems.lean` | done | 4 examples and 6 general safety properties, proved on every build. |
| `Main.lean` | done | The command line program Python calls. Takes 5 values, prints the result. Exit code 0 = rules run, 2 = needs human review, 1 = wrong arguments. |
| `run_rules.py` | done | Builds the Lean project (stops if any theorem fails), sends every patient to Lean, writes `results/rule_results.csv`, prints a summary. |
| `results/rule_results.csv` | done | One row per patient: id, the 4 inputs, Lean's result, `needs_review` (1 or 0), and the real `target`. |
| `notebooks/02_rule_evaluation.ipynb` | done | Scores each rule against the real `target`: precision, sensitivity, specificity, disease rate by number of rules fired, and the same results as plain patient counts (the charts used in the slides). |
| `RULES.md` | done | Every rule with its guideline source, what Lean proves about it, known limits, and a review form, written for a clinician. |

## How to run everything

Open a terminal in this folder (`D:\LEAN\poc\CardioPOC`).

1. Install the Python libraries (once):

   ```
   pip install -r requirements.txt
   ```

2. Look at the data: open `notebooks/01_eda.ipynb` in VS Code or Jupyter and run all cells.

3. Build the Lean project and prove every theorem:

   ```
   lake build
   ```

4. Try the Lean program by hand for one patient (id, restingBP, cholesterol, fasting sugar code, ECG code):

   ```
   .lake\build\bin\cardiopoc.exe 119250 94 229 0 1
   ```

   It prints `Abnormal resting ECG`.

5. Score all 1,000 patients (takes from about 30 seconds to a few minutes, depending on the computer):

   ```
   python run_rules.py
   ```

Expected summary:

```
Sent to human review: 65
     53  cholesterol is 0 (probably not measured)
     12  cholesterol is outside the codebook range 126 to 564
Scored by the rules:  935
    734  High cholesterol
    529  Stage 2 hypertension
    499  Abnormal resting ECG
    293  High fasting blood sugar
    150  Stage 1 hypertension
     48  No risk rule fired
```

(A patient can fire several rules, so the rule counts add up to more than 935.
The two hypertension rules never fire together, which Lean proves.)

6. See how good the rules are: open `notebooks/02_rule_evaluation.ipynb` and run all
   cells. It reads `results/rule_results.csv`, so run step 5 first.

## Known gaps and next steps

* **Fasting sugar and ECG rules have no general theorem**, only input checks, because
  they are simple yes/no codes.
* **Some patterns in the dataset are unusual for raw hospital records**, and the source does not
  explain them: it describes the data as real records from one hospital in India, but gives no
  hospital name, time period or ethics approval (see `data/raw/SOURCE.md`). So its
  numbers are for practice, not for clinical conclusions.
* **Next:** a clinician reviews `RULES.md`. Later, an LLM writes the same rules from text
  (pathway 1), and the same theorems and scoring are used to compare them with these
  hand-written rules.

## Data source

Doppala and Bhattacharyya (2021), *Cardiovascular_Disease_Dataset*, Mendeley Data,
DOI [10.17632/dzz48mvjht.1](https://doi.org/10.17632/dzz48mvjht.1), CC BY 4.0.
