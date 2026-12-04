# Evidence

Screenshots and terminal output collected while building, testing, destroying and rebuilding the environment (3 Dec 2026).
The server IP changed during the rebuild: **52.65.216.90** before the teardown, **54.153.146.70** after it.

## CI pipeline and source control

| File | Shows |
|---|---|
| [01-pr-review-required.png](01-pr-review-required.png) | Branch protection: a pull request cannot be merged without an approving review |
| [02-pipeline-feature-branch-green.png](02-pipeline-feature-branch-green.png) | Feature branch: all stages green, deploy stage skipped (deploy runs only on `main`) |
| [03-main-build1-deployed.png](03-main-build1-deployed.png) | First `main` build: all stages green, Trivy reports archived |
| [07-main-build2-failed-build3-fixed.png](07-main-build2-failed-build3-fixed.png) | A gate stopping a bad build: main #2 failed at the quality gate, nothing was pushed or deployed; fixed in #3 ([INCIDENTS.md](../INCIDENTS.md) #4) |
| [08-main-builds-1-to-5.png](08-main-builds-1-to-5.png), [09-main-builds-1-to-6.png](09-main-builds-1-to-6.png) | Build history on `main` |
| [10-test-trend-18-tests.png](10-test-trend-18-tests.png) | 18 JUnit tests passing on every build |

## Deployment, rolling update and rollback

| File | Shows |
|---|---|
| [04-app-api-info-browser.png](04-app-api-info-browser.png) | The app answering through the ingress, with the deployed version |
| [11-rollout-history-and-rollback.txt](11-rollout-history-and-rollback.txt) | Five rolling updates by the pipeline, then `kubectl rollout undo` from main-6 back to main-5 |

## Monitoring and alerts

| File | Shows |
|---|---|
| [05-grafana-dashboard.png](05-grafana-dashboard.png), [06-grafana-live-traffic.png](06-grafana-live-traffic.png) | Grafana dashboard (from `monitoring/dashboards/taskboard.json`), before and during test traffic |
| [12-alert-taskboarddown-firing.png](12-alert-taskboarddown-firing.png) | Alert test: TaskboardDown **firing**, TaskboardReplicasMissing pending |
| [13-alerts-recovered.png](13-alerts-recovered.png) | All alert rules back to inactive after recovery |
| [14-alert-test-timeline.txt](14-alert-test-timeline.txt) | Timeline: both alerts fired and resolved (from Prometheus' `ALERTS` series) |

## Destroy and rebuild

| File | Shows |
|---|---|
| [15-destroy-and-rebuild.txt](15-destroy-and-rebuild.txt) | `scripts/teardown.sh` destroyed 30 resources; `scripts/rebuild.sh` rebuilt everything in 20 min with no manual step |
| [16-rebuild-main-build1-green.png](16-rebuild-main-build1-green.png) | After the rebuild, the fresh Jenkins built and deployed `main` by itself |
