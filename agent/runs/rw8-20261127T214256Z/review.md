# Review of run rw8-20261127T214256Z

Reviewer notes, written after the run (the run itself had no intervention):

- The first verification failed in two steps, both defects of the harness's `agent/verify.sh`, not of the run: the web check ran in a copy of the application that had no `node_modules` (the harness now runs `npm ci` first, as CI does), and the Compose check could not find the `oracle` command the agent's own script uses (the harness now puts its `oracle` and `e2e` on the path). The second verification is the one recorded in `verify.json`.
