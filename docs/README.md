# Taskboard capstone: runbook

The Taskboard REST API (Spring Boot, unchanged) delivered from source code to a monitored deployment on AWS.
Everything is created from this repository: **Terraform** builds the AWS resources, **Ansible** configures the
server, **Jenkins** builds, checks and deploys every change, and **Prometheus/Grafana** watch it.

- Plain-language explanation of every part and answers to the review questions: [EXPLAINED.md](EXPLAINED.md)
- Incidents found and fixed while building it: [INCIDENTS.md](INCIDENTS.md)
- Mentor-injected failure drills: [FAILURE-DRILLS.md](FAILURE-DRILLS.md)
- Evidence (screenshots, alert test, rollback, destroy and rebuild): [evidence/](evidence/README.md)

## Architecture

```mermaid
flowchart LR
    dev["Developer laptop<br/>(WSL: git, Terraform, Ansible)"]

    subgraph gh["GitHub"]
        repo["taskboard-capstone<br/>main protected: PR + 1 review"]
    end

    subgraph aws["AWS ap-southeast-2"]
        state[("S3: Terraform state<br/>(created once, never destroyed)")]
        ecr[("ECR: taskboard images<br/>scan on push, immutable tags")]
        art[("S3: build artifacts<br/>(Trivy reports)")]
        subgraph vpc["VPC 10.20.0.0/16, public subnet"]
            subgraph ec2["EC2 m7i-flex.large (Ubuntu 24.04), Elastic IP, IAM instance role"]
                jenkins["Jenkins (container)<br/>JCasC, multibranch job"]
                sonar["SonarQube + PostgreSQL<br/>(containers)"]
                subgraph k3s["k3s (Kubernetes)"]
                    traefik["Traefik ingress :80"]
                    app["taskboard Deployment<br/>2 pods, probes, limits"]
                    prom["Prometheus<br/>+ node-exporter, kube-state-metrics"]
                    graf["Grafana :3000"]
                end
            end
        end
    end

    dev -- "git push / PR" --> repo
    dev -- "terraform apply" --> aws
    dev -- "ansible-playbook (SSH)" --> ec2
    repo -- "webhook" --> jenkins
    jenkins -- "analysis" --> sonar
    sonar -- "gate result (webhook)" --> jenkins
    jenkins -- "push image (instance role)" --> ecr
    jenkins -- "report" --> art
    jenkins -- "kubectl apply (namespace-scoped account)" --> app
    ecr -- "pull image" --> app
    traefik --> app
    prom -- "scrape /actuator/prometheus" --> app
    graf -- "query" --> prom
    dev -. "Terraform state" .- state
```

**The pipeline** (`Jenkinsfile`); a failing stage stops everything after it:

| # | Stage | Fails the build when |
|---|---|---|
| 1 | Checkout, compute the image tag `branch-build-commit` | — |
| 2 | Maven build and test (JUnit + JaCoCo coverage) | a test fails |
| 3 | SonarQube analysis + quality gate `capstone-gate` | coverage < 70 %, new bugs/vulnerabilities, unreviewed hotspots, new issues, new-code coverage < 80 %, duplication > 3 % |
| 4 | Docker multi-stage build | the image does not build |
| 5 | Trivy scan (report: HIGH+CRITICAL; gate: CRITICAL with a fix) | a fixable CRITICAL vulnerability that is not a documented exception in `.trivyignore.yaml` |
| 6 | Push to ECR (login through the EC2 instance role) | — |
| 7 | Deploy to k3s, **main only**; failed rollouts are undone automatically | pods do not become ready within 5 minutes |

## Repository layout

| Path | Contents |
|---|---|
| `pom.xml`, `src/` | The application (unchanged, except the Tomcat security pin in `pom.xml`) |
| `Dockerfile`, `.dockerignore` | Multi-stage image: Maven build stage, small JRE runtime, non-root user |
| `Jenkinsfile` | The pipeline above |
| `.trivyignore.yaml` | Documented, expiring vulnerability exceptions |
| `terraform/` | All AWS resources; remote state in S3 (`backend.hcl`) |
| `ansible/` | Host configuration: roles `common`, `docker`, `java`, `housekeeping`, `sonarqube`, `k3s`, `jenkins`, `monitoring` |
| `k8s/` | Namespace, ConfigMap, Deployment, Service, Ingress |
| `monitoring/` | Prometheus chart values and alert rules, Grafana dashboard JSON |
| `scripts/` | `rebuild.sh`, `teardown.sh`, `make-inventory.sh`, `host-housekeeping.sh` (cron) |
| `docs/` | This runbook, `EXPLAINED.md`, `INCIDENTS.md`, `FAILURE-DRILLS.md`, `evidence/` (screenshots and test output) |

## One-time setup (before the first build)

1. **Tools in WSL:** Terraform ≥ 1.10, AWS CLI v2, Ansible ≥ 2.16, JDK 17 + Maven (only to build locally).
2. **AWS login** (temporary credentials, no access keys): `aws login --remote --region ap-southeast-2`
3. **Terraform state bucket**, created once and never destroyed (versioned, public access blocked):
   ```bash
   B=taskboard-capstone-tfstate-<account-id>
   aws s3api create-bucket --bucket $B --region ap-southeast-2 --create-bucket-configuration LocationConstraint=ap-southeast-2
   aws s3api put-bucket-versioning --bucket $B --versioning-configuration Status=Enabled
   aws s3api put-public-access-block --bucket $B --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
   ```
4. **SSH key** for the server: `ssh-keygen -t ed25519 -f ~/.ssh/capstone`, then `eval $(ssh-agent -s) && ssh-add ~/.ssh/capstone`
5. **Secrets folder** `~/.capstone-secrets/` (mode 700, never in Git). Only one file is created by hand:
   `github_token`, a fine-grained token for this repository with Contents and Pull requests read-only,
   Commit statuses and Webhooks read and write. All other secrets (SonarQube, Jenkins and Grafana
   passwords, the SonarQube token) are generated by Ansible on the first run.
6. **GitHub:** protect `main` (require a PR, 1 approval, dismiss stale approvals, require the Jenkins status check, no bypass).

## Build everything

```bash
scripts/rebuild.sh
```

It writes your current IP into `terraform.tfvars`, runs `terraform apply`, writes the Ansible inventory from the
Terraform output, waits for SSH and runs the playbook. Jenkins starts with its whole configuration (JCasC), Ansible
points the GitHub webhook at the new address, and Jenkins indexes the repository and deploys `main` by itself.
Typical time: about 15-20 minutes.

Both Terraform and Ansible are idempotent: `terraform plan -detailed-exitcode` returns 0 and a second
`ansible-playbook site.yml` reports `changed=0`.

## Everyday operation

| Task | How |
|---|---|
| Change something | Branch, push, open a PR. Jenkins runs stages 1-6 on the branch and on the PR; a reviewer approves; merging to `main` deploys |
| See what runs | `curl http://<ip>/api/info` (version = image tag, hostname = pod) |
| Deployment history | `kubectl -n taskboard rollout history deployment/taskboard` (as user `devops` on the server) |
| Logins | Jenkins and SonarQube user `admin`, Grafana user `admin`; passwords in `~/.capstone-secrets/` (SonarQube: the file content + `#Sq9`) |
| Stop for the night | `aws ec2 stop-instances --instance-ids $(terraform -chdir=terraform output -raw instance_id)`; the Elastic IP keeps the address |

## Roll back

**Automatic:** if a deployment does not become ready within 5 minutes, the pipeline runs `kubectl rollout undo`.

**Manual** (on the server as `devops`, or from Jenkins):
```bash
kubectl -n taskboard rollout history deployment/taskboard          # list revisions and their builds
kubectl -n taskboard rollout undo deployment/taskboard             # back to the previous revision
kubectl -n taskboard rollout undo deployment/taskboard --to-revision=<n>
kubectl -n taskboard rollout status deployment/taskboard
```
The rolling update keeps 2 serving pods throughout (`maxUnavailable: 0`), so a rollback causes no downtime.
Then fix the cause through a pull request, so `main` matches what runs.

## Monitoring and alerts

- **Grafana** `http://<ip>:3000`, dashboard *Capstone / Taskboard overview*: replicas, pod restarts, error rate,
  running version, request rate, response time, pod CPU and memory, host CPU and memory, and the app's custom
  metrics `taskboard_tasks_total` and `taskboard_tasks_open`.
- **Prometheus** `http://<ip>:9090`, *Alerts* page. Rules (in `monitoring/prometheus-values.yaml`):

| Alert | Fires when | Severity |
|---|---|---|
| TaskboardDown | no pod can be scraped for 1 min | critical |
| TaskboardHighErrorRate | > 5 % of requests return 5xx for 1 min | critical |
| TaskboardSlowResponses | average response time > 1 s for 2 min | warning |
| TaskboardPodRestarting | > 2 restarts in 10 min | warning |
| TaskboardReplicasMissing | < 2 available replicas for 2 min | warning |
| HostHighMemory | host memory > 90 % for 5 min | warning |

## Troubleshooting

| Symptom | Check | Typical cause |
|---|---|---|
| Push does not start a build | GitHub repo > Settings > Webhooks > Recent deliveries | Jenkins IP changed (re-run Ansible), security group IP ranges outdated |
| Quality gate stage fails | SonarQube project page, *Background tasks* | Gate condition not met, or the SonarQube task crashed (see INCIDENTS.md #4) |
| Trivy stage fails | `trivy-report.txt` in the build's artifacts | Upgrade the library; document a justified exception only when no fix exists |
| Deploy stage times out | `kubectl -n taskboard get pods`, `describe pod`, `logs --previous` | ImagePullBackOff (tag or pull secret), probe failing, CrashLoopBackOff |
| Ansible run hangs or is unreachable | `ssh -i ~/.ssh/capstone ubuntu@<ip>` | IP changed (re-run `scripts/rebuild.sh` step 1), key not in ssh-agent |
| Admin ports time out | `curl -4 -s https://checkip.amazonaws.com` | Your IP changed: re-run `terraform apply` with the new IP |

## Teardown

```bash
scripts/teardown.sh
```

Runs `terraform destroy` and lists anything still tagged `Project=capstone` (only the state bucket should remain).
The ECR repository and the artifacts bucket are removed even when they still hold images or reports
(`force_delete` / `force_destroy`).

## Cost

One m7i-flex.large (free-plan eligible in this account), an Elastic IP, 30 GB gp3, ECR and S3 storage; no EKS,
NAT gateway or load balancer. Stop the instance when not in use and destroy everything at the end.
A zero-spend budget alerts on any charge.
