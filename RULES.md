# CardioPOC rule book (for clinician review)

This file lists every rule the system uses, in plain words, with its source. It is
written for a clinician to check. No programming knowledge is needed.

**What we ask of you:** read each rule card below, then fill in the short review form
at the end. It should take about 10 minutes. We most want to know whether each rule is
**clinically right**: the right cutoff, the right wording, and the right source.

## How the system works

1. Each rule is written in Lean, a language that a computer can check with mathematical proofs.
2. Before the rules may run, Lean proves a set of safety properties about them (listed below).
   If any proof fails, the program is not built, so an unchecked rule can never be used.
3. For each patient, the system either lists **which rules fired**, says
   **"No risk rule fired"**, or says **"NEEDS HUMAN REVIEW"** with a reason.
4. A doctor can then see exactly why each patient was flagged.

## Important: risk factors, not diagnoses

A fired rule means **"this patient has a known risk factor for heart disease"**. It does
**not** mean "this patient has heart disease". Every cutoff comes from a published
guideline or from the dataset's own codebook. None was tuned to fit the data.

## The data each rule sees

The dataset is the *Cardiovascular Disease Dataset* (Doppala and Bhattacharyya, 2021):
1,000 patients from one hospital in India, each with a diagnosis (heart disease yes or
no). The rules use only these 4 values:

| Value | Unit or codes | Notes |
|---|---|---|
| Resting blood pressure | mmHg | **One number only.** The codebook does not say systolic or diastolic; in this kind of dataset it is normally the systolic (upper) number. |
| Serum cholesterol | mg/dL | **Total** cholesterol only. No LDL or HDL. |
| Fasting blood sugar | 1 = above 120 mg/dL, 0 = not | **A yes/no flag only.** The actual sugar value is not given. |
| Resting ECG | 0 = normal, 1 = ST-T wave abnormality, 2 = probable or definite left ventricular hypertrophy (Estes' criteria) | Codes as defined by the dataset. |

## The rule cards

### R1: Blood pressure categories (ACC/AHA 2017)

Every blood pressure is placed in exactly one of the guideline's 4 categories. Only the two
hypertension categories count as a fired risk rule. A blood pressure below 94 or above 200
(outside the codebook range) is not placed anywhere: it is sent to human review instead.

| Category | Range (mmHg) | Fires a rule? | Disease rate in this dataset |
|---|---|---|---|
| Normal | below 120 | no | 16.5% (17 of 103) |
| Elevated | 120 to 129 | no | 24.2% (37 of 153) |
| Stage 1 hypertension | 130 to 139 | **yes, R1a** | 40.0% (60 of 150) |
| Stage 2 hypertension | 140 or more | **yes, R1b** | 75.8% (401 of 529) |

#### R1a Stage 1 hypertension

| | |
|---|---|
| **Fires when** | resting blood pressure is 130 to 139 mmHg |
| **The doctor sees** | `Stage 1 hypertension` |
| **Source** | ACC/AHA 2017 high blood pressure guideline: stage 1 hypertension is systolic 130 to 139 or diastolic 80 to 89 |
| **The rule in Lean** | `130 ≤ bp && bp < 140` |
| **Proved by Lean** | 129 does not fire, 130 and 139 do. Every blood pressure is in exactly one category, so stage 1 and stage 2 never fire together. Raising blood pressure never removes "hypertension" (it can only move from stage 1 to stage 2). |
| **Known limits** | Uses one number, so the diastolic part of the guideline is not checked. The European guideline (ESC/ESH 2018) calls 130 to 139 "high normal", not hypertension. |

#### R1b Stage 2 hypertension

| | |
|---|---|
| **Fires when** | resting blood pressure is 140 mmHg or more |
| **The doctor sees** | `Stage 2 hypertension` |
| **Source** | ACC/AHA 2017 high blood pressure guideline: stage 2 hypertension is systolic 140 or more or diastolic 90 or more |
| **The rule in Lean** | `140 ≤ bp` |
| **Proved by Lean** | 139 does not fire, 140 does. For any two patients, if it fires for one, it fires for anyone with a higher blood pressure. |
| **Known limits** | Same as R1a (one number only). Here the European guideline agrees: 140 or more is hypertension. |

### R2 High cholesterol

| | |
|---|---|
| **Fires when** | serum (total) cholesterol is 240 mg/dL or more |
| **The doctor sees** | `High cholesterol` |
| **Source** | NCEP ATP III (2001): total cholesterol below 200 is "desirable", 200 to 239 "borderline high", 240 or more "high" |
| **The rule in Lean** | `cholesterol ≥ 240` |
| **Proved by Lean** | 239 does not fire, 240 does. For any two patients, if it fires for one, it fires for anyone with a higher cholesterol. |
| **In this dataset** | Fires for 734 of 935 patients (the average cholesterol here is about 311). When it fires, 58.9% have disease, barely above the 55.1% average. |
| **Known limits** | Newer guidelines put more weight on LDL cholesterol and overall risk than on total cholesterol, but this dataset has only total cholesterol. Borderline high (200 to 239) is not flagged. |

### R3 High fasting blood sugar

| | |
|---|---|
| **Fires when** | the dataset's fasting blood sugar flag is 1 (above 120 mg/dL) |
| **The doctor sees** | `High fasting blood sugar` |
| **Source** | The dataset's codebook. We cannot use a guideline cutoff because the actual value is not given. |
| **The rule in Lean** | `fastingBloodSugar == 1` |
| **Proved by Lean** | Nothing specific yet (it is a yes/no flag). A value other than 0 or 1 is sent to human review. |
| **In this dataset** | When it fires, 80.9% have disease, the highest of all rules. |
| **Known limits** | 120 mg/dL is not a standard cutoff. The American Diabetes Association uses 126 mg/dL or more for diabetes and 100 to 125 for prediabetes. |

### R4 Abnormal resting ECG

| | |
|---|---|
| **Fires when** | the resting ECG code is 1 (ST-T wave abnormality) or 2 (probable or definite left ventricular hypertrophy) |
| **The doctor sees** | `Abnormal resting ECG` |
| **Source** | The dataset's codebook. Code 1 is T wave inversion and/or ST elevation or depression of more than 0.05 mV. Code 2 uses Estes' criteria. |
| **The rule in Lean** | `restingECG == 1 \|\| restingECG == 2` (`\|\|` means "or") |
| **Proved by Lean** | Nothing specific yet. A code other than 0, 1 or 2 is sent to human review. |
| **In this dataset** | When it fires, 71.1% have disease. |
| **Known limits** | Codes 1 and 2 are quite different findings, but they are combined into one rule. |

## When the system asks a human instead

The system checks the inputs before any rule runs. If something looks wrong, it does
not guess.

| Problem | What the doctor sees | Patients in this dataset |
|---|---|---|
| Blood pressure outside the codebook range 94 to 200 | `NEEDS HUMAN REVIEW: resting blood pressure ... is outside the codebook range 94 to 200` | 0 |
| Cholesterol is 0 | `NEEDS HUMAN REVIEW: cholesterol is 0 (probably not measured)` | 53 |
| Cholesterol outside the codebook range 126 to 564 | `NEEDS HUMAN REVIEW: cholesterol ... is outside the codebook range 126 to 564` | 12 |
| Fasting sugar flag not 0 or 1, or ECG code not 0, 1 or 2 | `NEEDS HUMAN REVIEW: ...` | 0 |
| A value is missing or not a number | `NEEDS HUMAN REVIEW: ... is missing or unreadable` | 0 |

Lean proves that **every** patient with cholesterol 0, and **every** patient with blood
pressure below 94 or above 200, is sent to human review, whatever their other values are.
It also proves the blood pressure borders: 93 and 201 go to review, while 94 and 200 do not.
So an impossible value such as a blood pressure of 0 is never quietly called "Normal".

## Values we did not use, and why

| Value | Why it is left out |
|---|---|
| Slope of the peak exercise ST segment | Separates the two groups almost perfectly, and has an unexplained code 0. Needs a clinician's view first. |
| Chest pain type | Typical angina shows the **lowest** disease rate, the opposite of what we would expect. Needs a clinician's view first. |
| Number of major vessels (imaging) | Close to a diagnosis itself, not a risk factor. |
| Age, sex, exercise induced angina | Almost no link to disease in this dataset. |

## What Lean guarantees, and what it does not

**Lean guarantees** that each rule does exactly what this file says, for every possible
patient, not just test cases. For example, two mistakes we made on purpose were caught:

* a stage 2 rule written as "140 to 180 mmHg" (a patient at 181 would not fire), and
* a stage 2 rule written as "139 or more" (139 would be in two categories).

In both cases Lean refused to build the program.

**Lean cannot guarantee** that the chosen cutoff or guideline is clinically right. A rule
using 150 instead of 140 would pass the same proofs. **That is the question for you.**

## Review form

Please tick one box per rule and add a comment where needed.

| Rule | Agree as it is | Change needed | Remove | Comment |
|---|---|---|---|---|
| R1a Stage 1 hypertension (130 to 139) | [ ] | [ ] | [ ] | |
| R1b Stage 2 hypertension (140 or more) | [ ] | [ ] | [ ] | |
| R2 High cholesterol (240 or more) | [ ] | [ ] | [ ] | |
| R3 High fasting blood sugar (flag, above 120) | [ ] | [ ] | [ ] | |
| R4 Abnormal resting ECG (code 1 or 2) | [ ] | [ ] | [ ] | |
| Human review checks | [ ] | [ ] | [ ] | |

Open questions:

1. For blood pressure, should we follow ACC/AHA 2017 (USA) or ESC/ESH (Europe)? They disagree about 130 to 139.
2. Should ECG codes 1 and 2 be two separate rules?
3. Would a "number of risk factors" rule be useful? If so, which guideline or cutoff should it follow?
4. Should any value we left out (for example chest pain type) be added, and how?
5. Is the wording the doctor sees (for example "Stage 1 hypertension") clear?

Reviewer: ____________________ Date: ____________

## Sources

* Whelton PK, Carey RM, Aronow WS, et al. *2017 ACC/AHA/AAPA/ABC/ACPM/AGS/APhA/ASH/ASPC/NMA/PCNA
  Guideline for the Prevention, Detection, Evaluation, and Management of High Blood Pressure
  in Adults.* Hypertension. 2018;71:e13-e115.
* Williams B, Mancia G, et al. *2018 ESC/ESH Guidelines for the management of arterial
  hypertension.* European Heart Journal. 2018;39:3021-3104.
* Expert Panel on Detection, Evaluation, and Treatment of High Blood Cholesterol in Adults.
  *Executive Summary of the Third Report of the National Cholesterol Education Program (NCEP)
  Adult Treatment Panel III.* JAMA. 2001;285(19):2486-2497.
* American Diabetes Association. *Standards of Care in Diabetes*, section on diagnosis
  (fasting plasma glucose 126 mg/dL or more for diabetes).
* Doppala BP, Bhattacharyya D. *Cardiovascular_Disease_Dataset.* Mendeley Data, 2021.
  DOI [10.17632/dzz48mvjht.1](https://doi.org/10.17632/dzz48mvjht.1). CC BY 4.0.

## Version history

| Version | Date | Change |
|---|---|---|
| 1 | 2026-11 | 4 rules. Blood pressure was one rule: 140 mmHg or more. |
| 2 | 2026-11-27 | Blood pressure split into the ACC/AHA 2017 stages (R1a and R1b), with a proof that every blood pressure falls in exactly one category. |
| 3 | 2026-11-27 | Blood pressure outside the codebook range 94 to 200 now goes to human review, with proofs. No result in this dataset changed. |
