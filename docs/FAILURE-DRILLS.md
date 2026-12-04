# Failure drills

Three faults injected by the mentor into the running environment. Each one was diagnosed and fixed,
with the fix going in through a pull request where code changed.

Method used for every drill:
1. Find where it stopped (Jenkins stage view, or `kubectl -n taskboard get pods` for a running-app fault).
2. Read the evidence: the stage log, the SonarQube or Trivy report, `kubectl describe pod`, `kubectl logs`, Grafana and Prometheus.
3. Restore service first if users are affected (`kubectl rollout undo`), then fix the cause through a PR.
4. Write it up: symptom, root cause, fix, prevention.

## Drill 1: _title_

- **Date / time:**
- **Symptom:** what was seen, and where (stage, alert, error message)
- **Diagnosis:** the commands and pages checked, and what they showed
- **Root cause:**
- **Fix:** (PR link)
- **Prevention:** what would catch it earlier, or stop it happening again

## Drill 2: _title_

- **Date / time:**
- **Symptom:**
- **Diagnosis:**
- **Root cause:**
- **Fix:**
- **Prevention:**

## Drill 3: _title_

- **Date / time:**
- **Symptom:**
- **Diagnosis:**
- **Root cause:**
- **Fix:**
- **Prevention:**
