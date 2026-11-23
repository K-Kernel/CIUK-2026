#!/usr/bin/env bash
# Acceptance checks for drill 1 (cluster from a bare server).
#
# Run on the head node. As root, the checks for stages 2 and 4 work
# (ssh names time munge slurm nodes srun). Run the rest as the test user
# once stage 5 has made it: the NFS check writes into $HOME, and root's
# home is not shared.
#
#   ./verify.sh                every check, in build order
#   ./verify.sh nfs munge      only these checks
#   ./verify.sh --list         check names
#
# Settings come from inventory.env next to this script. Exit status is 0
# only when every selected check passes. The script writes small files
# under $HOME/.ciuk-verify and runs short Slurm jobs; it changes nothing else.
#
# Timed runs: export DRILL_START=$(date +%s) at the start and every run
# prints the elapsed minutes. Keep a record with:
#   ./verify.sh | tee -a ../drill-log/<date>-drill1.txt

set -uo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [[ -f $here/inventory.env ]]; then
  # shellcheck source=/dev/null
  source "$here/inventory.env"
fi

HEAD=${HEAD:-head}
COMPUTE=${COMPUTE:-c1 c2}
TEST_USER=${TEST_USER:-$(id -un)}
SHARED_DIRS=${SHARED_DIRS:-/home}
PARTITION=${PARTITION:-}
MPI_MODULE=${MPI_MODULE:-}
MPI_RANKS_PER_NODE=${MPI_RANKS_PER_NODE:-2}
SITE_MODULEPATH=${SITE_MODULEPATH:-}
WORKLOADS=${WORKLOADS:-pytorch md hpl}
WORKLOAD_OUT_DIR=${WORKLOAD_OUT_DIR:-$HOME/ciuk-jobs}
MAX_SKEW=${MAX_SKEW:-5}
T=${VERIFY_TIMEOUT:-20}

read -r -a nodes <<<"$COMPUTE"
ncomp=${#nodes[@]}
work=$HOME/.ciuk-verify
part=()
if [[ -n $PARTITION ]]; then part=(-p "$PARTITION"); fi

checks=(ssh names time nfs munge slurm nodes srun users apptainer mpi modules workloads)

npass=0
nfail=0
failed=()
cur=""

pass() { printf 'PASS  %-9s %s\n' "$cur" "$*"; npass=$((npass + 1)); }
fail() { printf 'FAIL  %-9s %s\n' "$cur" "$*"; nfail=$((nfail + 1)); failed+=("$cur"); }
hint() { printf '      hint: %s\n' "$*"; }

# joined ITEMS...: the items separated by "; ".
joined() {
  local s
  s=$(printf '%s; ' "$@")
  printf '%s' "${s%; }"
}

# on NODE CMD...: run a command string on a node; the head runs it locally.
on() {
  local h=$1
  shift
  if [[ $h == "$HEAD" ]]; then
    timeout "$T" bash -c "$*"
  else
    timeout "$T" ssh -n -o BatchMode=yes -o ConnectTimeout=5 "$h" "$*"
  fi
}

# Same as on, but passes stdin through (for the munge round trip).
pipe_on() {
  local h=$1
  shift
  timeout "$T" ssh -o BatchMode=yes -o ConnectTimeout=5 "$h" "$*"
}

check_ssh() {
  local n down=()
  for n in "${nodes[@]}"; do
    on "$n" true >/dev/null 2>&1 || down+=("$n")
  done
  if ((${#down[@]})); then
    fail "no passwordless ssh from $(hostname -s) to: ${down[*]}"
    hint "ssh -v ${down[0]} true shows whether the host key or the authorised key is the problem"
  else
    pass "ssh to ${nodes[*]}"
  fi
}

check_names() {
  local n h out first probs=()
  [[ $(hostname -s) == "$HEAD" ]] || probs+=("this host says it is '$(hostname -s)', inventory says HEAD=$HEAD")
  for h in "$HEAD" "${nodes[@]}"; do
    getent hosts "$h" >/dev/null || probs+=("$h does not resolve on $HEAD")
  done
  for n in "${nodes[@]}"; do
    if ! out=$(on "$n" "hostname -s; for h in $HEAD ${nodes[*]}; do getent hosts \$h >/dev/null || echo MISSING \$h; done" 2>/dev/null); then
      probs+=("$n unreachable")
      continue
    fi
    first=$(head -n1 <<<"$out")
    [[ $first == "$n" ]] || probs+=("$n says its hostname is '$first'")
    while read -r _ h; do
      [[ -n $h ]] && probs+=("$h does not resolve on $n")
    done < <(grep '^MISSING ' <<<"$out")
  done
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    hint "hostnamectl set-hostname <name> on each node; every node needs every name in /etc/hosts (or DNS)"
  else
    pass "$HEAD ${nodes[*]} resolve everywhere and hostnames match"
  fi
}

check_time() {
  local n t0 t1 t2 skew worst=0 probs=()
  for n in "${nodes[@]}"; do
    t0=$(date +%s)
    t1=$(on "$n" date +%s 2>/dev/null)
    t2=$(date +%s)
    if [[ ! $t1 =~ ^[0-9]+$ ]]; then
      probs+=("$n unreachable")
      continue
    fi
    skew=$((t1 - (t0 + t2) / 2))
    skew=${skew#-}
    if ((skew > worst)); then worst=$skew; fi
    if ((skew > MAX_SKEW)); then probs+=("$n is ${skew}s off"); fi
  done
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    hint "chronyc tracking on each node; munge rejects credentials when clocks drift"
  else
    pass "clocks agree within ${worst}s (limit ${MAX_SKEW}s)"
  fi
}

check_nfs() {
  local n d fs got tag probs=()
  for n in "${nodes[@]}"; do
    for d in $SHARED_DIRS; do
      fs=$(on "$n" findmnt -n -o FSTYPE -T "$d" 2>/dev/null)
      [[ $fs == nfs* ]] || probs+=("$d on $n is ${fs:-not mounted}")
    done
  done
  tag=v$$-$RANDOM
  if mkdir -p "$work" 2>/dev/null && echo "$tag" >"$work/nfs-$tag-$HEAD" 2>/dev/null; then
    for n in "${nodes[@]}"; do
      got=$(on "$n" cat "$work/nfs-$tag-$HEAD" 2>/dev/null)
      [[ $got == "$tag" ]] || probs+=("$n cannot read a file written on $HEAD in $work")
      on "$n" "echo $tag > $work/nfs-$tag-$n" >/dev/null 2>&1
      got=$(cat "$work/nfs-$tag-$n" 2>/dev/null)
      [[ $got == "$tag" ]] || probs+=("$HEAD cannot read a file written on $n in $work")
    done
    rm -f "$work/nfs-$tag-"*
  else
    probs+=("cannot write to $work")
  fi
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    if ((EUID == 0)); then hint "you are root and /root is not shared: run as $TEST_USER"; fi
    hint "exportfs -v on $HEAD; findmnt -T /home on a compute node; the firewall on $HEAD must allow nfs, mountd, rpc-bind"
  else
    pass "$SHARED_DIRS mounted over NFS on ${nodes[*]}; files cross both ways"
  fi
}

check_munge() {
  local n probs=()
  if ! command -v munge >/dev/null; then
    fail "munge is not installed on $HEAD"
    return
  fi
  for n in "${nodes[@]}"; do
    munge -n 2>/dev/null | pipe_on "$n" unmunge 2>/dev/null | grep -q 'STATUS: *Success' || probs+=("$HEAD to $n")
    on "$n" munge -n 2>/dev/null | unmunge 2>/dev/null | grep -q 'STATUS: *Success' || probs+=("$n to $HEAD")
  done
  if ((${#probs[@]})); then
    fail "credential rejected: $(joined "${probs[@]}")"
    hint "same /etc/munge/munge.key on every node (owner munge, mode 0400), munge running, clocks in sync"
  else
    pass "credentials decode both ways between $HEAD and ${nodes[*]}"
  fi
}

check_slurm() {
  local out
  if ! command -v scontrol >/dev/null; then
    fail "scontrol not found on $HEAD"
    return
  fi
  out=$(timeout "$T" scontrol ping 2>&1)
  if grep -q 'is UP' <<<"$out"; then
    pass "$(grep -m1 'is UP' <<<"$out")"
  else
    fail "controller not answering: $(head -n1 <<<"$out")"
    hint "systemctl status slurmctld, then read SlurmctldLogFile (or journalctl -u slurmctld)"
  fi
}

check_nodes() {
  local out n st good=() probs=()
  if ! out=$(timeout "$T" sinfo -h -N -o '%N %T' 2>&1); then
    fail "sinfo failed: $(head -n1 <<<"$out")"
    return
  fi
  for n in "${nodes[@]}"; do
    st=$(awk -v n="$n" '$1 == n { print $2; exit }' <<<"$out")
    case $st in
      idle | mixed | allocated | completing | planned) good+=("$n=$st") ;;
      "") probs+=("$n missing from sinfo") ;;
      *) probs+=("$n is $st") ;;
    esac
  done
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    hint "scontrol show node <name> | grep -i reason; after a fix: scontrol update nodename=<name> state=resume"
  else
    pass "${good[*]}"
  fi
}

check_srun() {
  local out rc n miss=()
  out=$(timeout 90 srun "${part[@]}" --immediate=30 -N "$ncomp" --ntasks-per-node=1 hostname -s 2>&1)
  rc=$?
  for n in "${nodes[@]}"; do
    grep -qx "$n" <<<"$out" || miss+=("$n")
  done
  if ((rc == 0 && ${#miss[@]} == 0)); then
    pass "srun -N $ncomp ran on ${nodes[*]}"
  else
    fail "srun -N $ncomp (exit $rc): ${miss[*]:+no output from ${miss[*]}. }$(grep -m1 -iE 'error|denied|unable' <<<"$out")"
    hint "slurmd log on the compute node; firewall must allow slurmctld 6817, slurmd 6818 and srun's ports"
  fi
}

check_users() {
  local want n got probs=()
  if ! id "$TEST_USER" >/dev/null 2>&1; then
    fail "$TEST_USER does not exist on $HEAD"
    return
  fi
  want="$(id -u "$TEST_USER") $(id -g "$TEST_USER")"
  for n in "${nodes[@]}"; do
    got=$(on "$n" "id -u $TEST_USER && id -g $TEST_USER" 2>/dev/null | tr '\n' ' ')
    got=${got% }
    [[ $got == "$want" ]] || probs+=("$n has uid/gid '${got:-none}' (want $want)")
  done
  if [[ $(id -un) == "$TEST_USER" ]] && ((ncomp >= 2)); then
    on "${nodes[0]}" "ssh -n -o BatchMode=yes -o ConnectTimeout=5 ${nodes[1]} true" >/dev/null 2>&1 ||
      probs+=("$TEST_USER cannot ssh from ${nodes[0]} to ${nodes[1]} without a password")
  fi
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    hint "create the user with a fixed UID/GID everywhere (or enrol the nodes in FreeIPA); keys and known_hosts in the shared home"
  else
    pass "$TEST_USER has uid/gid $want on every node"
  fi
}

check_apptainer() {
  local h v ver="" miss=()
  for h in "$HEAD" "${nodes[@]}"; do
    v=$(on "$h" apptainer --version 2>/dev/null)
    if [[ -n $v ]]; then ver=$v; else miss+=("$h"); fi
  done
  if ((${#miss[@]})); then
    fail "apptainer missing on: ${miss[*]}"
    hint "EPEL has an apptainer package"
  else
    pass "$ver on every node"
  fi
}

# mpi_ok OUTPUT NP: true when NP ranks reported, spread over every compute
# node, and the allreduce result was right.
mpi_ok() {
  local out=$1 np=$2 lines hosts
  grep -q '^allreduce ok' <<<"$out" || return 1
  lines=$(grep -cE "^rank [0-9]+ of $np on " <<<"$out")
  hosts=$(grep -E "^rank [0-9]+ of $np on " <<<"$out" | awk '{ print $NF }' | sort -u | wc -l)
  ((lines == np && hosts == ncomp))
}

check_mpi() {
  local np=$((ncomp * MPI_RANKS_PER_NODE)) load="" out how
  local src=$here/checks/mpi_hello.c exe=$work/mpi_hello
  if [[ -n $MPI_MODULE ]]; then load="module load $MPI_MODULE && "; fi
  mkdir -p "$work"
  if ! out=$(timeout 60 bash -lc "${load}mpicc -O1 -o '$exe' '$src'" 2>&1); then
    fail "could not compile checks/mpi_hello.c: $(tail -n1 <<<"$out")"
    hint "check MPI_MODULE in inventory.env against the names in: bash -lc 'module avail'"
    return
  fi
  for how in "srun --mpi=pmix" "srun --mpi=pmi2" "srun"; do
    out=$(timeout 90 bash -lc "${load}$how ${part[*]} --immediate=30 -N $ncomp -n $np '$exe'" 2>&1)
    if mpi_ok "$out" "$np"; then
      pass "$np ranks on $ncomp nodes, allreduce ok, launched with '$how'"
      return
    fi
  done
  out=$(timeout 120 bash -lc "${load}salloc ${part[*]} --immediate=30 -N $ncomp -n $np mpirun '$exe'" 2>&1)
  if mpi_ok "$out" "$np"; then
    pass "$np ranks on $ncomp nodes, allreduce ok, launched with salloc + mpirun"
    return
  fi
  fail "no launcher ran $np ranks across $ncomp nodes. Last output: $(tail -n2 <<<"$out" | tr '\n' ' ')"
  hint "srun --mpi=list shows the PMI types this Slurm supports; mpirun needs ssh or Slurm support between nodes"
}

check_modules() {
  local h miss=() noload=() nopath=()
  for h in "$HEAD" "${nodes[@]}"; do
    if ! on "$h" "bash -lc 'type module' >/dev/null 2>&1"; then
      miss+=("$h")
      continue
    fi
    if [[ -n $MPI_MODULE ]]; then
      on "$h" "bash -lc 'module load $MPI_MODULE && command -v mpirun' >/dev/null 2>&1" || noload+=("$h")
    fi
    if [[ -n $SITE_MODULEPATH ]]; then
      on "$h" "bash -lc 'case :\$MODULEPATH: in *:$SITE_MODULEPATH:*) ;; *) exit 1 ;; esac'" >/dev/null 2>&1 || nopath+=("$h")
    fi
  done
  if [[ -n $SITE_MODULEPATH ]] && ! compgen -G "$SITE_MODULEPATH/*" >/dev/null; then
    nopath+=("($SITE_MODULEPATH is empty)")
  fi
  if ((${#miss[@]} + ${#noload[@]} + ${#nopath[@]})); then
    local msg="${miss[*]:+no module command on ${miss[*]}. }${noload[*]:+module load $MPI_MODULE fails on ${noload[*]}. }${nopath[*]:+site modules not in MODULEPATH on ${nopath[*]}.}"
    fail "${msg% }"
    if ((${#miss[@]} + ${#noload[@]})); then
      hint "pick one module system (Lmod or environment-modules) and initialise it in /etc/profile.d on every node"
    fi
    if ((${#nopath[@]})); then
      hint "login shells on every node need $SITE_MODULEPATH in MODULEPATH, and it needs at least one modulefile"
    fi
  else
    pass "module command works on every node${MPI_MODULE:+, $MPI_MODULE loads}${SITE_MODULEPATH:+, $SITE_MODULEPATH in MODULEPATH}"
  fi
}

check_workloads() {
  local acct rc w st src done_=() miss=()
  acct=$(timeout "$T" sacct -a -X -n -P -S today -o JobName,State 2>&1)
  rc=$?
  if ((rc == 0)) && ! grep -qi 'disabled' <<<"$acct"; then
    src="sacct"
    for w in $WORKLOADS; do
      if grep -q "^$w|COMPLETED" <<<"$acct"; then
        done_+=("$w")
      else
        st=$(awk -F'|' -v w="$w" '$1 == w { s = $2 } END { print s }' <<<"$acct")
        miss+=("$w (${st:-not run today})")
      fi
    done
  else
    src="CIUK_DONE lines in $WORKLOAD_OUT_DIR/*.out (Slurm accounting is off)"
    for w in $WORKLOADS; do
      if grep -qs "^CIUK_DONE job=$w " "$WORKLOAD_OUT_DIR"/*.out; then done_+=("$w"); else miss+=("$w"); fi
    done
  fi
  if ((${#miss[@]})); then
    fail "not completed: $(joined "${miss[@]}"). Source: $src"
    hint "submit from $WORKLOAD_OUT_DIR with sbatch; read the .out file of the failed job"
  else
    pass "${done_[*]} completed (source: $src)"
  fi
}

usage() {
  sed -n '2,/^$/{s/^# \{0,1\}//;p}' "${BASH_SOURCE[0]}"
}

case ${1:-} in
  -h | --help)
    usage
    exit 0
    ;;
  --list)
    printf '%s\n' "${checks[@]}"
    exit 0
    ;;
esac

sel=("$@")
((${#sel[@]})) || sel=("${checks[@]}")
for c in "${sel[@]}"; do
  if [[ " ${checks[*]} " != *" $c "* ]]; then
    echo "unknown check '$c' (try --list)" >&2
    exit 2
  fi
done

stamp="$(date '+%F %T') on $(hostname -s) as $(id -un)"
if [[ ${DRILL_START:-} =~ ^[0-9]+$ ]]; then
  stamp+=", t+$((($(date +%s) - DRILL_START) / 60))m"
fi
echo "drill 1 verify, $stamp"

for c in "${sel[@]}"; do
  cur=$c
  "check_$c"
done

echo "$npass/$((npass + nfail)) passed${failed[*]:+, failing: ${failed[*]}}"
((nfail == 0))
