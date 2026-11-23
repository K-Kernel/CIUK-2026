# CIUK 2026 final prep

Practice repo for the Durham team's CIUK Cluster Challenge final in Manchester, 2 to 4 December 2026. Each drill copies the shape of one onsite challenge. You get a spec in `docs/`, stub scripts that list the steps (you write the code), and a `verify.sh` per drill that tells you when each stage works.

## Onsite schedule

| Day | Time | Event |
|---|---|---|
| Wed 2 Dec | daytime | Travel, hotel check-in |
| Wed 2 Dec | 6pm | Pre-CIUK event at the Gas Works |
| Thu 3 Dec | 9am | Arrive at Manchester Central |
| Thu 3 Dec | 10am to 1pm | Cluster Challenge Treasure Hunt |
| Thu 3 Dec | 2pm to 5pm | Alces Flight Challenge |
| Thu 3 Dec | 6:30pm | CIUK Evening Event at Manahatta |
| Fri 4 Dec | 9am | Arrive at Manchester Central |
| Fri 4 Dec | 10am to 1pm | OCF Challenge |
| Fri 4 Dec | 2:15pm | Awards presentation |

## Drills

| Drill | Practises for | Spec | Code | Target |
|---|---|---|---|---|
| 1 | Alces Flight: a cluster built from one bare server | docs/10-drill-cluster.md | drill1-cluster/ | 13 checks pass by t+2h15 |
| 2 | OCF: monitoring, logs, alerts, hardening | docs/20-drill-monitoring.md | drill2-monitoring/ | 12 checks plus the alert test pass by t+1h30 |
| 3 | Treasure hunt | docs/30-treasure-hunt.md | none | team process and revision |

The targets sit well under the 3-hour onsite slots on purpose. Onsite, the same 3 hours also cover reading a brief you have not seen and, for Alces Flight, the user guide and the pitch.

## Practice plan

| Date | Session | Done when |
|---|---|---|
| Tue 24 Nov | Setup (docs/00-setup.md): GitHub repo, practice host, base image, chat webhook | everyone can push; /dev/kvm exists on the host |
| Wed 25 Nov | Drill 1 untimed: stages 01 to 04 | ssh names time munge slurm nodes srun pass |
| Thu 26 Nov | Drill 1 untimed: stages 05, 06 and the workloads | all 13 drill 1 checks pass once |
| Fri 27 Nov | Drill 2 untimed; user guide and pitch drafts (docs/40) | all drill 2 checks and fire pass once |
| Sat 28 Nov | Drill 1 timed, from scratch | drill log with minute marks |
| Sun 29 Nov | Drill 2 timed, from scratch; treasure hunt mini drill | drill log |
| Mon 30 Nov | Drill 1 timed with roles swapped (docs/roles.md) | drill log; slow stages rewritten |
| Tue 1 Dec | Drill 2 timed with roles swapped; packing (docs/50); cheat sheets printed | ready to travel |
| Wed 2 Dec | Travel, no new work | |

Move days around lectures if you need to, but keep the order: an untimed pass first, timed runs after, and a role swap before the final.

## Working in this repo

1. Create the GitHub repo and push this scaffold (docs/00-setup.md has the commands).
2. Copy `drill1-cluster/inventory.env.example` to `inventory.env`, and `drill2-monitoring/monitor.env.example` to `monitor.env`. Both copies are gitignored.
3. Pick a stage, read its header, write the code below the header, and run its checks, for example `./verify.sh nfs`.
4. Commit each time a check turns to PASS. On timed runs put the elapsed time in the message: `git commit -am "drill1: nfs passes (t+34m)"`.
5. After a timed run, copy `drill-log/TEMPLATE.md` to `drill-log/<date>-drill<N>.md` and fill it in.
6. For a review, zip the committed state with `git archive -o review.zip HEAD`. It leaves out the env files and anything else that is not committed.

## Rules for the scripts

- Every script must be safe to run twice. Onsite a stage will fail halfway and you will rerun it.
- One numbered script per stage, so a teammate can take a stage over in the middle of a run.
- Settings live in the env files, never inside the scripts.
- Anything typed by hand during a drill goes into a script or the drill log before the next run.
- No secrets in git: webhook URLs, passwords, munge keys, private keys. The `.gitignore` covers the usual names; read `git status` before each commit.
- The lint workflow runs shellcheck on every push. Fix its warnings before the next drill.

## Onsite use

Ask the organisers before the final whether prepared scripts and internet access are allowed during the challenges. If they are, clone this repo onto the head node at the start. If they are not, the drills still give you the speed, and the cheat sheets (docs/60-cheatsheet.md) go on paper.

## verify.sh output

```
drill 1 verify, 2026-11-28 14:03:11 on head as ciuk, t+37m
PASS  ssh       ssh to c1 c2
PASS  names     head c1 c2 resolve everywhere and hostnames match
FAIL  nfs       /opt/apps on c2 is xfs
      hint: exportfs -v on head; findmnt -T /home on a compute node; the firewall on head must allow nfs, mountd, rpc-bind
...
9/13 passed, failing: nfs mpi modules workloads
```

`./verify.sh --list` names the checks, and `./verify.sh nfs munge` runs only those. The exit status is 0 only when every selected check passes, so `./verify.sh nfs && git commit -am "nfs passes"` works.

## Layout

- `docs/00-setup.md`: GitHub, practice hosts, chat webhook, laptops
- `docs/10-drill-cluster.md`: drill 1 spec (Alces Flight style)
- `docs/20-drill-monitoring.md`: drill 2 spec (OCF style)
- `docs/30-treasure-hunt.md`: hunt process and revision list
- `docs/40-pitch-and-user-guide.md`: templates
- `docs/50-onsite-checklist.md`: kit and day plan
- `docs/60-cheatsheet.md`: your one-page command sheets
- `docs/roles.md`: who does what in each challenge
- `drill1-cluster/`: `inventory.env.example`, stage stubs `01-host-kvm.sh` to `06-software.sh`, `templates/` (cloud-init and slurm.conf skeletons), `workloads/` (pytorch, md, hpl job stubs), `checks/mpi_hello.c`, `verify.sh` (ready to run)
- `drill2-monitoring/`: `monitor.env.example`, stage stubs `10-node-exporter.sh` to `40-hardening.sh`, config stubs (`compose.yaml`, `prometheus/`, `loki/`, `alloy/`, `grafana/provisioning/`), `verify.sh` (ready to run)
- `drill-log/TEMPLATE.md`: copy per timed run
- `.github/workflows/lint.yml`: shellcheck on push
