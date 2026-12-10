# Fuchka Express DevOps

An end-to-end Jenkins, Docker, Terraform, and Zabbix operations lab for a small three-tier shop app. Defaults identify the demo shop as **Montaser's Tetul Special 🌶️**; update the owner and flavor in `app/frontend/index.html` before using your own deployment.

> **Lab boundary:** the repository contains deployment and controlled-chaos automation, but does not install software on your machines, create AWS resources, configure Jenkins/Zabbix, or generate screenshots. Run the steps only in infrastructure you own or are authorized to administer. Keep credentials in Jenkins Credentials and never commit real `.env` files, keys, or screenshots containing secrets.

## Architecture

```mermaid
flowchart LR
  G[GitHub push / webhook] --> J[Jenkins controller]
  J --> L[shop Linux agent]
  J --> W[account-pc Windows inbound agent]
  J -->|build and push| D[Docker Hub]
  D -->|SSH: compose pull / up| S[shop host]
  U[Browser] --> F[Frontend: Nginx]
  F --> B[Backend: Node.js API]
  B --> DB[(PostgreSQL)]
  T[Terraform pipeline] --> AWS[AWS EC2 + security group]
  S --> Z[Zabbix server / War Room]
  W --> Z
  AWS -->|active agent| Z
  J --> Z
  Z --> A[Telegram or email alerts]
```

## Repository map

```text
app/                         Three-tier app, tests, Compose, deploy Jenkinsfile
jenkins/                     Morning report, two kitchens, Terraform, chaos pipelines
scripts/linux/               Linux kitchen and shop-side collectors/deployment
scripts/windows/             Windows kitchen
terraform/                   AWS EC2, security group, and Zabbix agent user_data
zabbix/                      Docker Compose and host/trigger/alert setup guide
screenshots/                 Evidence captured from your own running services
```

## Before you start

1. Use a Linux host for Jenkins/shop and a Windows host for the inbound agent. Install Java supported by your chosen Jenkins LTS, Docker Engine + Compose on shop, and PowerShell on Windows.
2. Install Jenkins LTS from the official [Linux package instructions](https://www.jenkins.io/doc/book/installing/linux/) (`apt`/`dnf`) and enable the `jenkins` systemd service. On Windows, use the official [Windows MSI instructions](https://www.jenkins.io/doc/book/installing/windows/) and keep the agent running as a service. Complete the initial unlock and install Pipeline, Git, SSH Agent, Credentials Binding, HTML Publisher, and GitHub plugins.
3. Configure nodes named `shop` (Linux, SSH launch, label `linux`) and `account-pc` (Windows, inbound launch, label `windows`). Make sure each node has the tools used by its pipelines: Git, Bash/Python, Docker/Compose, Node.js 22, and curl on the Linux executor; Git and PowerShell on Windows. Set the Jenkins **System Message** to `Fuchka Express CI: run by "Montaser Islam"`.
4. Create Jenkins credentials (IDs used below): `dockerhub-creds` (username/password), `shop-ssh-key` (SSH private key), `db-password` (secret text), and `aws-credentials` (AWS access key ID/secret key). Configure SSH `known_hosts` for the shop on the Jenkins agent; keep host-key checking enabled.
5. On shop, use `/home/ubuntu/fuchka-express` as the deployment directory, install Docker/Compose and `curl`, and grant only the deployment account the required Compose permissions. Set up a DNS name or private IP reachable by Jenkins. Do not expose Jenkins, PostgreSQL, or Zabbix to the public internet.
6. Set `SHOP_HOST`, `SHOP_USER`, and `DOCKERHUB_NAMESPACE` as Jenkins global environment properties for the relevant jobs. Use public Docker Hub repositories for the two app images, or separately configure an appropriately scoped pull-only credential on shop. Store a random password of at least 32 URL-safe characters in `db-password`. On shop, allow the deploy user to read/write the deployment directory.

### Jenkins jobs

Create Pipeline jobs from SCM for:

| Job | Script | Configuration |
|---|---|---|
| App deploy | `app/Jenkinsfile` | GitHub hook trigger; set `SHOP_HOST`, `SHOP_USER`, `DOCKERHUB_NAMESPACE`; add webhook URL `<JENKINS_URL>/github-webhook/` in GitHub |
| Morning report | `jenkins/Jenkinsfile.morning-report` | Schedule is in the pipeline; set `SHOP_HOST`, `SHOP_USER` |
| Two kitchens | `jenkins/Jenkinsfile.two-kitchens` | Build with `TARGET=linux`, `windows`, or `both` |
| Eid Rush | `jenkins/Jenkinsfile.eid-rush` | Set required Terraform parameters and AWS credential ID |
| Eid over | `jenkins/Jenkinsfile.eid-over` | Set Terraform parameters; destroy requires `CONFIRM=destroy` |
| Chaos monkey | `jenkins/Jenkinsfile.chaos-monkey` | Manual only; requires `CONFIRM_CHAOS=I_OWN_THIS_LAB` and an interactive approval |

#### Create the Morning report job

1. In Jenkins, select **New Item**, enter `Morning report`, choose **Pipeline**, and select **OK**.
2. In the job configuration, under **Pipeline**, set **Definition** to **Pipeline script from SCM** and **SCM** to **Git**.
3. Enter this repository's URL, choose its default branch (for example, `*/main`), and add repository credentials if it is private.
4. Set **Script Path** to `jenkins/Jenkinsfile.morning-report`, then select **Save**.
5. Open the job and select **Build Now** to run it. The Jenkinsfile schedules the job daily with `H 8 * * *`; no additional build trigger is needed.

Before building, configure `SHOP_HOST` and `SHOP_USER` in Jenkins: open **Manage Jenkins → System → Global Properties**, enable **Environment variables**, and add both names. Set `SHOP_HOST` to the shop server's private IP address or DNS name reachable from the Linux agent (no `http://` or `ssh://` prefix), and `SHOP_USER` to the Linux account the agent should use for SSH.

The job also requires a Linux agent labeled `linux` with Git and Python 3, the `shop-ssh-key` credential for that account, and SSH access to shop. Configure the shop host key in the agent's `known_hosts` and keep host-key checking enabled.

For app deployments, configure the job SCM to this repository. The Jenkinsfile checks out the same commit that triggered the webhook. The deployment keeps the previously healthy tag on the shop and switches back to it if the new version fails its health check. Set Docker Hub namespace and image names consistently.

## Mission runbook

### Morning report

The scheduled pipeline collects hostname, uptime, 1-minute load, `free -m`, `df -h`, top five CPU processes, `docker ps`, and `ss -tulpn` from shop. It publishes `report/index.html` with grades and archives both HTML and JSON. Disk grades are A below 60%, B below 75%, C below 85%, and F at/above 85%; an F marks the build unstable.

### Two kitchens

The Linux branch removes only stale `fuchka-*` files from `/tmp`, rotates the app log directory, and prints a summary. The Windows branch reports disk/service state and cleans only its dedicated `%TEMP%\\FuchkaKitchen` workspace. Set `FUCHKA_LOG_DIR` on the Linux node when the default `$HOME/fuchka-express/logs` is not the app log location.

### App deploy and rollback

The frontend is served by Nginx, which proxies `/api/` to the Node backend; PostgreSQL is private to the Compose network. Images are tagged with the Git short SHA. The Jenkinsfile logs in using `dockerhub-creds`, transfers `db-password` over SSH stdin into a mode-600 remote `.env`, deploys, then performs a final health check over SSH. A failed health check restores the last successful image tag automatically; a tag is promoted to last-good only after the pipeline health check passes.

To demonstrate rollback, first deploy a healthy commit and then use a **separate, temporary test commit** that causes the backend health endpoint to fail. Do this only in a lab; don't leave a broken commit on the shared/default branch. Capture the failed health check and rollback log, then revert the test change.

### Eid Rush (AWS)

The state backend uses an existing S3 bucket and Terraform's S3 lock file (`use_lockfile = true`). Bootstrap the bucket once outside this stack with versioning and encryption enabled, then provide backend config through `TF_CLI_ARGS_init` or `terraform init -backend-config=...`; never put AWS keys in backend config or the repository. Set the AWS region, unique bucket/key, Zabbix server address, and a narrow SSH CIDR (or disable SSH ingress by setting the rule accordingly). The instance type is `t3.micro`; verify current account eligibility, region limits, and pricing before applying. `eid-over` requires the exact text `destroy`.

The user_data installs Zabbix Agent 2 and configures active checks with host metadata `EidRush`. In Zabbix, create an auto-registration action matching that metadata and link the Linux agent template.

### Night Watchman (Zabbix)

Start the provided Compose stack with a private `.env` file and change every sample password. The Zabbix web UI is published on host port 8088 by default; restrict it to a trusted network. Add the shop, Jenkins, Windows agent, and EC2 hosts using their agent interfaces. Link the Linux/Windows OS templates and create the app HTTP health check against `http://<shop-host>:8080/health`. Add triggers for CPU >80% for five minutes, filesystem use >85%, app/backend unavailable, and Jenkins unavailable. Configure Telegram media type/action with bot token and chat ID in the Zabbix UI, never in Git. Build a dashboard containing hosts, CPU/memory/filesystem graphs, and the current problem list.

### Chaos Night controls and incident notes

The chaos job is intentionally not webhook- or cron-triggered. It selects one bounded action only after the user enters the explicit confirmation and approves the Jenkins input. It targets the configured shop host and has built-in cleanup for CPU and temporary-file tests; the backend-stop action restores the Compose service even if the script exits. CPU stress is capped to one worker for three minutes; the disk test creates at most 128 MiB and refuses to run below 2 GiB free. These caps may not cross your trigger thresholds, so run only on a disposable, monitored lab with a maintenance window and enough free disk. Verify a Zabbix problem and recovery before running another experiment.

Record actual times from Jenkins and Zabbix below after the exercise; do not estimate them from the pipeline duration.

| Postmortem field | Record after the authorized exercise |
|---|---|
| What happened / action | _Fill in the selected action and impact_ |
| Chaos start / detection time | _Use timestamps from Jenkins and Zabbix_ |
| Root cause | _Fill in the observed cause_ |
| Fix / recovery time | _Fill in the corrective action and recovery timestamp_ |
| MTTD / MTTR | _Calculate from the recorded timestamps_ |
| What to improve next time | _Add monitoring, guardrails, or runbook improvements_ |

### What I learned

| Problem faced | How it was solved |
|---|---|
| _Record a real issue_ | _Record the fix and validation_ |
| _Record a real issue_ | _Record the fix and validation_ |

## Evidence screenshots

Capture genuine screenshots from your environment; no sample or fabricated evidence is included. Browser screenshots must show the URL bar. Every terminal screenshot must first show the output of `whoami && hostname && date`. Store only non-sensitive captures here and embed each image below.

| Evidence | Screenshot |
|---|---|
| S1 Jenkins dashboard, System Message, agent entries | ![S1 Jenkins dashboard](screenshots/S1-butler-1.jpg) |
| S2 Morning Report HTML grade card | ![S2 Morning Report](screenshots/S2-report-card.jpg) |
| S3 `TARGET=both` parallel kitchen run | ![S3 Two kitchens](screenshots/S3-two-kitchens.jpg) |
| S4 Green deploy and personalized app in browser | ![S4 Shop open](screenshots/S4-shop-open.jpg) |
| S5 Broken test commit, failed health check, automatic rollback | ![S5 Rollback](screenshots/S5-rollback.jpg) |
| S6 Eid Rush approval, apply, and EC2 | ![S6 Eid Rush](screenshots/S6-eid-rush.jpg) |
| S7 Eid-over destroy success | ![S7 Eid over](screenshots/S7-eid-over.jpg) |
| S8 Zabbix War Room dashboard | ![S8 War Room](screenshots/S8-war-room.png) |
| S9 Alert and Resolved message | ![S9 Telegram alert](screenshots/S9-telegram.png) |
| S10 Chaos pipeline output and Zabbix problem timeline | ![S10 Chaos Night](screenshots/S10-chaos.png) |

## Validation and safety

Run app tests with `cd app/backend && npm ci && npm test`. Validate Terraform with `terraform -chdir=terraform fmt -check -recursive`, then initialize with your private backend config before `validate`/`plan`. Do not apply or destroy AWS resources until you have reviewed the plan, confirmed the account/region, and approved the Jenkins prompt. Never commit credentials, private state, Terraform plans, Zabbix `.env`, or raw terminal output that contains secrets.
