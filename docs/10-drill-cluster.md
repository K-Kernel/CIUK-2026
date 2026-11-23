# Drill 1: a cluster from one bare server

Copies the shape of the Alces Flight challenge (Thu 3 Dec, 2pm to 5pm). The real brief will differ in its details, so the drill trains the parts that come up in any cluster build.

## Brief

You have root on one bare Linux server. Build a small HPC cluster on it out of VMs, make it usable for a research group, run their workloads, and present it.

## Requirements

| ID | Requirement | verify.sh checks |
|---|---|---|
| R1 | Three VMs on the server: `head` (login node, Slurm controller, NFS server), `c1` and `c2` (compute). Hostnames set, every name resolves on every node, passwordless ssh from head to the compute nodes. | ssh, names |
| R2 | Clocks in sync on every node (chrony). | time |
| R3 | `/home` and `/opt/apps` exported from head over NFS, mounted on c1 and c2, and mounted again after a reboot. | nfs |
| R4 | munge with one shared key on every node. | munge |
| R5 | Slurm: controller on head, slurmd on c1 and c2, partition `compute` as the default, nodes idle, jobs run on both nodes. | slurm, nodes, srun |
| R6 | A test user with the same UID and GID on every node, and passwordless ssh between nodes for that user. Stretch: FreeIPA. | users |
| R7 | Apptainer on every node. | apptainer |
| R8 | Open MPI across nodes through Slurm. | mpi |
| R9 | One module system on every node, with site modules on the shared `/opt/apps`. | modules |
| R10 | Three workloads finish as COMPLETED: `pytorch` (CPU training), `md` (GROMACS or LAMMPS on both nodes), `hpl` (both nodes). | workloads |
| R11 | A one-page user guide and a 5-minute pitch (docs/40). | by hand |

## Stages and target times

The target is all 13 checks passing by t+2:15.

| Stage | Script | Checks passing after it | Target |
|---|---|---|---|
| Host ready | 01-host-kvm.sh | none yet (`virsh list --all` works) | t+0:15 |
| VMs and base config | 02-vms.sh | ssh names time | t+0:30 |
| NFS | 03-nfs.sh | none yet (`findmnt -T /home` on c1 shows nfs4) | t+0:45 |
| munge and Slurm | 04-munge-slurm.sh | munge slurm nodes srun | t+1:15 |
| Users | 05-users.sh | users nfs | t+1:25 |
| Software | 06-software.sh | apptainer mpi modules | t+1:45 |
| Workloads | workloads/*.sbatch | workloads | t+2:15 |

Start the big downloads (base image, PyTorch image or wheels, MD code) at t+0, in the background.

With four people, the work splits after t+0:30 (docs/roles.md): one person on NFS and then users, one on munge and Slurm, one on software and workloads, and one on the user guide, the pitch and a verify.sh run every 15 minutes.

## Running the checks

verify.sh runs on head. Clone the repo there (or copy it with scp) as root after stage 2, and again in the test user's home after stage 5.

```
cd ciuk26-final/drill1-cluster
cp inventory.env.example inventory.env      # first time, then edit
./verify.sh ssh names time                  # as root after stage 2
./verify.sh munge slurm nodes srun          # as root after stage 4
./verify.sh                                 # as the test user from stage 5 on
```

For a timed run, set the start time once on head and keep the output:

```
export DRILL_START=$(date +%s)
./verify.sh | tee -a ../drill-log/2026-11-28-drill1.txt
```

## Pitfalls that cost time

- firewalld's default zone blocks NFS and Slurm traffic between nodes. Decide the firewall policy for the cluster network in stage 2: a trusted zone for the cluster subnet, or explicit services and ports.
- munge needs the identical key file on every node, owned by munge:munge with mode 0400, and clocks within a few seconds of each other.
- The munge and slurm users need the same UID and GID on every node. Create them before installing the packages.
- `hostname -s` must match the NodeName in slurm.conf. A cloud image can boot as `localhost` until cloud-init sets the name.
- Take the node lines in slurm.conf from `slurmd -C`. A node that claims more CPUs or memory than it has goes to drain or inval.
- After a slurm.conf change, the same file goes on every node, then `scontrol reconfigure` (or restart the daemons).
- A node stuck in `down` after a fix comes back with `scontrol update nodename=c1 state=resume`.
- `srun --mpi=list` shows whether Slurm can start MPI ranks itself (pmix, pmi2). Without that, run mpirun inside an allocation.
- NFS home directories with SELinux enforcing need the `use_nfs_home_dirs` boolean.
- Container images for PyTorch are several GB. On venue Wi-Fi that can take a long time, so start the pull at t+0.

## Stretch goals

In the order we would try them:

1. slurmdbd with MariaDB on head, so `sacct` works.
2. FreeIPA on head with the compute nodes enrolled.
3. Spack on `/opt/apps` generating the site modules.
4. The same cluster built with OpenFlight, the tooling Alces publishes (Flight Solo, flight-hunter, flight-profile). Read the Slurm multinode build method once: https://openflighthpc.github.io/docs.openflighthpc.org/latest/docs/flight-solo/cluster-build-methods/slurm-multinode-openstack/

## Reset for a timed run

```
./02-vms.sh --destroy          # on the bare server
export DRILL_START=$(date +%s)
```

Go back to stage 1 only when the host itself is new.
