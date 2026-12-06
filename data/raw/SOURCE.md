# Data source

**Cardiovascular_Disease_Dataset**, version 1 (published 16 April 2021)
Bhanu Prakash Doppala and Debnath Bhattacharyya, Mendeley Data.
DOI: [10.17632/dzz48mvjht.1](https://doi.org/10.17632/dzz48mvjht.1)
License: CC BY 4.0 (free to use, the authors must be credited).
Origin: one multispecialty hospital in India (hospital not named).

Files in this folder are the original downloads, unchanged. Do not edit them;
any cleaning should write a new file somewhere else.

| File | Bytes | SHA-256 |
|---|---|---|
| Cardiovascular_Disease_Dataset.csv | 43,633 | 9376367dde41e79e432d6402ea5d9e44223fc318ff54ed09966d721923947d1e |
| Cardiovascular_Disease_Dataset_Description.pdf | 429,713 | ba341780562d4f81b5bd4298d01b067d6af00dbf0192869221c828d6a0b0467a |

The SHA-256 values match the ones Mendeley publishes, so the files arrived intact.

## What the source says about how the data was collected

Checked on 2026-11-27 against two sources:

* The Mendeley page: https://data.mendeley.com/datasets/dzz48mvjht/1
* The authors' paper that uses this dataset: Doppala BP, Bhattacharyya D, Janarthanan M, Baik N.
  *A Reliable Machine Intelligence Model for Accurate Identification of Cardiovascular Diseases
  Using Ensemble Techniques.* Journal of Healthcare Engineering, 2022. DOI 10.1155/2022/2585235,
  PubMed Central PMC8923755.

| Question | What the sources say |
|---|---|
| Where is the data from? | Both say it was acquired from one multispecialty hospital in India, 1,000 subjects. |
| Real, synthetic, generated or rebalanced? | Both describe it as hospital data. Neither says it was synthetic, generated, augmented or rebalanced. |
| Hospital name, time period, collection method | Not given in either source. |
| Ethics approval, patient consent, anonymisation | Not mentioned in either source. |
| Data availability in the paper | "Available from the corresponding author upon request." |

So the source does not explain the unusual patterns found in the EDA (all 65 odd cholesterol values
belong to patients with disease, all 180 slope 0 patients are healthy, and nobody has blood pressure
between 112 and 119). We treat the dataset as practice data, not as a basis for clinical conclusions.
