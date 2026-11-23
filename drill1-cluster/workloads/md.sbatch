#!/usr/bin/env bash
#SBATCH --job-name=md
#SBATCH --nodes=2
#SBATCH --ntasks-per-node=2
#SBATCH --time=00:20:00
#SBATCH --output=%x-%j.out
#
# Workload 2 (R10): a short molecular dynamics run over MPI on both nodes.
# Submit from WORKLOAD_OUT_DIR:  cd ~/ciuk-jobs && sbatch <repo>/drill1-cluster/workloads/md.sbatch
#
# To write:
#   - Pick GROMACS or LAMMPS and one install route: EPEL package, container
#     image, or Spack. Time each route once at home and keep the fastest.
#   - A small input that finishes in a few minutes (LAMMPS ships bench/in.lj;
#     GROMACS has public benchmark sets). Keep the input in the repo or
#     note where to download it.
#   - module load the site module from stage 6, then launch with srun
#     (or mpirun if your Slurm has no PMIx).
#   - Print the performance line the code reports (ns/day or timesteps/s).

set -euo pipefail
echo "start $(date -Is) on $(hostname -s), nodes: ${SLURM_JOB_NODELIST}"

# Your workload goes here. Delete the next two lines once it runs.
echo "md.sbatch: workload not written yet" >&2
exit 1

echo "end $(date -Is)"
# Keep as the last line: verify.sh reads it when Slurm accounting is off.
echo "CIUK_DONE job=${SLURM_JOB_NAME} id=${SLURM_JOB_ID}"
