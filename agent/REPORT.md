# Report of the agent runs

Written by `agent/lib/report.py` from the files under `agent/runs/`.

## Run 1 to 8: the application built stage by stage

| Stage | Run | Model | Cost USD | Minutes | Turns | Tool calls |
|---|---|---|---|---|---|---|
| rw1 | rw1-20261127T184719Z | claude-opus-5-5 | 7.26 | 24 | 85 | 84 |
| rw2 | rw2-20261127T192416Z | claude-opus-5-5 | 2.27 | 8 | 48 | 47 |
| rw3 | rw3-20261127T193343Z | claude-opus-5-5 | 4.88 | 13 | 59 | 58 |
| rw4 | rw4-20261127T194718Z | claude-opus-5-5 | 3.75 | 12 | 52 | 51 |
| rw5 | rw5-20261127T200604Z | claude-opus-5-5 | 6.71 | 22 | 112 | 111 |
| rw6 | rw6-20261127T210131Z | claude-opus-5-5 | 6.45 | 21 | 90 | 89 |
| rw7 | rw7-20261127T212602Z | claude-opus-5-5 | 0.98 | 12 | 32 | 31 |
| rw8 | rw8-20261127T214256Z | claude-opus-5-5 | 2.48 | 12 | 51 | 50 |
| **sum** | | | **34.77** | **123** | **529** | **521** |

Stage runs were allowed logged interventions; none was needed in the agent's work (see each `interventions.md`). Harness defects found by a run are listed in its `review.md` where there is one, and fixed in the repository's history.

## The full runs (rw9), from an empty folder

| Run | Packages | Cost USD | Minutes | Turns | Tool calls | Verify | Interventions |
|---|---|---|---|---|---|---|---|
| rw9-20261127T225115Z | source | 27.17 | 66 | 235 | 234 | all pass | none |
| rw9-20261128T000024Z | source | 26.34 | 57 | 240 | 239 | failed: secrets | none |
| rw9-20261128T010101Z | source | 26.75 | 63 | 212 | 211 | all pass | none |
| rw9-20261128T190235Z | source | 23.53 | 67 | 228 | 227 | all pass | none |
| rw9-20261128T201246Z | source | 26.24 | 63 | 220 | 219 | all pass | none |
| rw9-20261128T211924Z | source | 25.23 | 59 | 219 | 218 | all pass | none |

**Pass rate: 5 of 6 full runs passed every verify step.**

### Where the full runs differ

| Step | 20261127 | 20261128 | 20261128 | 20261128 | 20261128 | 20261128 |
|---|---|---|---|---|---|---|
| build | pass | pass | pass | pass | pass | pass |
| compose | pass | pass | pass | pass | pass | pass |
| conformance | pass | pass | pass | pass | pass | pass |
| e2e | pass | pass | pass | pass | pass | pass |
| manifests | pass | pass | pass | pass | pass | pass |
| oracle | pass | pass | pass | pass | pass | pass |
| restore | pass | pass | pass | pass | pass | pass |
| secrets | pass | fail | pass | pass | pass | pass |
| site | pass | pass | pass | pass | pass | pass |
| test | pass | pass | pass | pass | pass | pass |
| web | pass | pass | pass | pass | pass | pass |

### The oracle history of each run (runs of the oracle before the last red turned green)

- rw9-20261127T225115Z: 9 oracle runs, 5 green
- rw9-20261128T000024Z: 9 oracle runs, 8 green
- rw9-20261128T010101Z: 16 oracle runs, 11 green
- rw9-20261128T190235Z: 7 oracle runs, 6 green
- rw9-20261128T201246Z: 12 oracle runs, 9 green
- rw9-20261128T211924Z: 9 oracle runs, 6 green

