# Setup

Do this on Tue 24 Nov so the drills can start the next day.

## GitHub repo

One person creates it, everyone else clones it.

```
unzip ciuk26-final.zip && cd ciuk26-final
git init -b main
git add .
git commit -m "Scaffold for CIUK 2026 final prep"
gh repo create ciuk26-final --private --source=. --push
```

Without the gh CLI: create an empty private repo on github.com, then run `git remote add origin git@github.com:<owner>/ciuk26-final.git` and `git push -u origin main`.

Add teammates under Settings, Collaborators. Each person makes an SSH key (`ssh-keygen -t ed25519`), adds the `.pub` file to their GitHub account, and clones the repo.

Install shellcheck locally as well (`dnf install ShellCheck` from EPEL, `apt install shellcheck`, or `brew install shellcheck`) and run `shellcheck -S warning <script>` before pushing.

## Practice host for drill 1

Drill 1 needs one Linux machine you have root on, with hardware virtualisation:

```
ls -l /dev/kvm              # must exist
nproc; free -g; df -h /var  # aim for 8 or more cores, 16 GB RAM, 100 GB free disk
```

Options, best first:

1. A spare Linux desktop or a lab machine from the department. Ask today, since arranging one can take days.
2. A teammate's Linux laptop with 16 GB RAM. Three 4 GB VMs fit if the laptop does little else during the drill.
3. A cloud VM that exposes KVM: Google Cloud offers nested virtualisation on Intel machine types, and AWS bare-metal (`.metal`) instances expose KVM. Check `/dev/kvm` right after the first boot, and stop the machine after each session because these cost real money.

COSMA accounts do not give root, so COSMA cannot host drill 1.

Use Rocky Linux 9 on the host and in the VMs. The base image URL is in `drill1-cluster/inventory.env.example`. If the onsite server runs a different distribution, the stages keep their order and only package names change.

## Practice host for drill 2

The drill 1 VMs work well: run the stack on head and monitor head, c1 and c2. If head runs short of memory with both drills on it (`free -m`), raise `HEAD_RAM_MB` in `inventory.env` and recreate it. A single cloud VM with 2 vCPUs and 4 GB RAM also works, with node_exporter on itself as the only target.

## Chat webhook for alerts

Drill 2 sends alerts to a chat channel. Make a private Discord server (Server Settings, Integrations, Webhooks, New Webhook) or a Slack workspace with an incoming webhook, put the URL in `drill2-monitoring/monitor.env` as `WEBHOOK_URL`, and never commit it. The OCF challenge material we found mentions Slack, so practise on Slack if any of you has a workspace you can use.

## Laptops

Each person needs: an ssh client and key, git, tmux, an editor they are fast in, and the repo cloned. Test ssh from every laptop to the practice host before the first drill.
