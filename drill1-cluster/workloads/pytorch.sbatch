#!/usr/bin/env bash
#SBATCH --job-name=pytorch
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=2
#SBATCH --time=00:20:00
#SBATCH --output=%x-%j.out
#
# Workload 1 (R10): CPU PyTorch training run.
# Submit from WORKLOAD_OUT_DIR:  cd ~/ciuk-jobs && sbatch <repo>/drill1-cluster/workloads/pytorch.sbatch
#
# To write:
#   - train.py next to this file: a small model (an MLP is enough) on
#     synthetic or downloaded data, a few epochs, the loss printed per
#     epoch and the time per epoch at the end.
#   - Run it from an Apptainer image (apptainer exec <image>.sif python3
#     train.py) or a venv under /opt/apps. Torch images are several GB:
#     time the pull at home, and onsite start it early.
#   - Set the thread count from SLURM_CPUS_PER_TASK.

set -euo pipefail
echo "start $(date -Is) on $(hostname -s)"

# Your workload goes here. Delete the next two lines once it runs.
echo "pytorch.sbatch: workload not written yet" >&2
exit 1

echo "end $(date -Is)"
# Keep as the last line: verify.sh reads it when Slurm accounting is off.
echo "CIUK_DONE job=${SLURM_JOB_NAME} id=${SLURM_JOB_ID}"
