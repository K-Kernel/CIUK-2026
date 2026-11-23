# User guide and pitch templates

The Alces Flight challenge material we found includes user documentation and a pitch. Draft both before the final, so that onsite you only fill in the details.

## User guide

One page, written for a researcher who has never used the cluster.

```
# <cluster name> user guide

## Logging in
ssh <user>@<head address>. SSH keys only; send your public key to <contact>.

## Storage
/home/<user>: shared by every node, <size>, no backups.
/opt/apps: shared software, read-only for users.

## Software
module avail, then module load <name>.
Containers: apptainer exec <image>.sif <command>.

## Running jobs
Partition compute: <n> nodes, <cores> cores and <memory> per node, <max time> per job.
Example batch script: <a 10-line sbatch with its #SBATCH lines>
Submit with sbatch job.sh, watch with squeue --me, cancel with scancel <id>,
and look back with sacct -j <id>.

## MPI jobs
Load the MPI module in the batch script and start the program with srun.
Example: <5 lines>

## Getting help
<contact>. Include the job ID, the path to the script and the .out file.
```

Test it: a teammate who did not build the cluster follows the guide from a fresh login and runs the example job without asking anything.

## Pitch

Check the brief for the real length and audience. Default shape for 5 minutes:

| Time | Content | Speaker |
|---|---|---|
| 0:00 | The cluster in one diagram: head (login, Slurm controller, NFS), c1, c2, the network | |
| 1:00 | The choices and the reason for each: NFS for /home, Slurm with cgroups, the module system, Apptainer for the ML stack | |
| 2:30 | Evidence: verify.sh output and the workload results (loss curve, ns/day, HPL Gflops) | |
| 3:30 | What broke during the build and how you fixed it | |
| 4:15 | With another day: accounting, central identity, monitoring | |
| 4:45 | Questions | |

One slide per row, numbers on the slides, and every speaker able to answer questions on every row.
