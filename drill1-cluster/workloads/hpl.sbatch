#!/usr/bin/env bash
#SBATCH --job-name=hpl
#SBATCH --nodes=2
#SBATCH --ntasks-per-node=2
#SBATCH --time=00:20:00
#SBATCH --output=%x-%j.out
#
# Workload 3 (R10): HPL across both compute nodes.
# Submit from WORKLOAD_OUT_DIR:  cd ~/ciuk-jobs && sbatch <repo>/drill1-cluster/workloads/hpl.sbatch
#
# To write:
#   - Build HPL 2.3 against OpenBLAS and Open MPI on the shared /opt/apps
#     (or use a container). Keep the build commands in 06-software.sh or a
#     script of their own.
#   - HPL.dat in workloads/hpl/: P x Q equal to the rank count, N sized to
#     about 60 to 80 percent of the compute nodes' total memory.
#   - Launch with srun (or mpirun), then print the line with the Gflops
#     result and the PASSED/FAILED residual check.

set -euo pipefail
echo "start $(date -Is) on $(hostname -s), nodes: ${SLURM_JOB_NODELIST}"

# Your workload goes here. Delete the next two lines once it runs.
echo "hpl.sbatch: workload not written yet" >&2
exit 1

echo "end $(date -Is)"
# Keep as the last line: verify.sh reads it when Slurm accounting is off.
echo "CIUK_DONE job=${SLURM_JOB_NAME} id=${SLURM_JOB_ID}"
