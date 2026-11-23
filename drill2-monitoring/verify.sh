#!/usr/bin/env bash
# Acceptance checks for drill 2 (monitoring, logs, alerts, hardening).
#
# Run on the monitoring host:
#   ./verify.sh                  every check except fire
#   ./verify.sh dashboard alert  only these checks
#   ./verify.sh fire             send failed SSH logins, time the alert
#   ./verify.sh --list           check names
#
# Settings come from monitor.env next to this script. Needs curl and
# python3. The hardening check needs root: run it with sudo, or set up
# passwordless sudo. Exit status is 0 only when every selected check passes.
#
# fire sends FIRE_ATTEMPTS logins as ciuk-intruder-N to SSH_TARGET, from
# this host. fail2ban ignores the host's own addresses by default, but a
# remote SSH_TARGET will ban this host once the attempts pass its maxretry.

set -uo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [[ -f $here/monitor.env ]]; then
  # shellcheck source=/dev/null
  source "$here/monitor.env"
fi

default_selector='{job="sshd"}'
PROM_URL=${PROM_URL:-http://localhost:9090}
LOKI_URL=${LOKI_URL:-http://localhost:3100}
GRAFANA_URL=${GRAFANA_URL:-http://localhost:3000}
GRAFANA_AUTH=${GRAFANA_AUTH:-admin:admin}
GRAFANA_TOKEN=${GRAFANA_TOKEN:-}
EXPECTED_NODES=${EXPECTED_NODES:-1}
SSH_SELECTOR=${SSH_SELECTOR:-$default_selector}
DASH_TAG=${DASH_TAG:-ciuk}
MIN_PANELS=${MIN_PANELS:-4}
PANEL_KEYWORDS=${PANEL_KEYWORDS:-cpu mem disk ssh}
RULE_KEYWORD=${RULE_KEYWORD:-ssh}
CHAT_TYPES=${CHAT_TYPES:-slack discord webhook teams telegram}
HARDEN_HOSTS=${HARDEN_HOSTS:-local}
SSH_TARGET=${SSH_TARGET:-localhost}
FIRE_ATTEMPTS=${FIRE_ATTEMPTS:-6}
FIRE_TIMEOUT=${FIRE_TIMEOUT:-240}
FIRE_POLL=${FIRE_POLL:-10}
T=${VERIFY_TIMEOUT:-10}

checks=(prometheus targets nodes loki sshlogs grafana datasources dashboard alert contact policy hardening)
extra=(fire)

npass=0
nfail=0
nwarn=0
nskip=0
failed=()
cur=""

pass() { printf 'PASS  %-11s %s\n' "$cur" "$*"; npass=$((npass + 1)); }
fail() { printf 'FAIL  %-11s %s\n' "$cur" "$*"; nfail=$((nfail + 1)); failed+=("$cur"); }
warn() { printf 'WARN  %-11s %s\n' "$cur" "$*"; nwarn=$((nwarn + 1)); }
skip() { printf 'SKIP  %-11s %s\n' "$cur" "$*"; nskip=$((nskip + 1)); }
hint() { printf '      hint: %s\n' "$*"; }
info() { printf '      %s\n' "$*"; }

# joined ITEMS...: the items separated by "; ".
joined() {
  local s
  s=$(printf '%s; ' "$@")
  printf '%s' "${s%; }"
}

http() { curl -fsS --max-time "$T" "$@"; }
graf() {
  if [[ -n $GRAFANA_TOKEN ]]; then
    http -H "Authorization: Bearer $GRAFANA_TOKEN" "$GRAFANA_URL$1"
  else
    http -u "$GRAFANA_AUTH" "$GRAFANA_URL$1"
  fi
}
promq() { http -G --data-urlencode "query=$1" "$PROM_URL/api/v1/query"; }
lokiq() { http -G --data-urlencode "query=$1" "$LOKI_URL/loki/api/v1/query"; }

# JSON helpers: jq_ MODE [ARGS] reads JSON on stdin.
read -r -d '' PY <<'EOF'
import json, re, sys

mode, args = sys.argv[1], sys.argv[2:]
try:
    d = json.load(sys.stdin)
except Exception as e:
    print("ERR bad JSON: %s" % e)
    sys.exit(3)

def walk_panels(ps, out):
    for p in ps or []:
        if p.get("type") == "row":
            walk_panels(p.get("panels"), out)
        else:
            out.append(p.get("title") or "")

def matcher_ok(m, labels):
    name, op, val = m
    have = labels.get(name, "")
    if op == "=":
        return have == val
    if op == "!=":
        return have != val
    if op == "=~":
        return re.fullmatch(val, have) is not None
    if op == "!~":
        return re.fullmatch(val, have) is None
    return False

def route_matches(route, labels):
    ms = list(route.get("object_matchers") or [])
    for s in route.get("matchers") or []:
        g = re.match(r'^\s*([\w.]+)\s*(=~|!~|!=|=)\s*"?(.*?)"?\s*$', s)
        if g:
            ms.append(list(g.groups()))
    return all(matcher_ok(m, labels) for m in ms)

def receivers_for(route, labels, inherited=""):
    recv = route.get("receiver") or inherited
    hits = []
    for child in route.get("routes") or []:
        if route_matches(child, labels):
            hits += receivers_for(child, labels, recv)
            if not child.get("continue"):
                break
    return hits or [recv]

if mode == "targets":
    ts = d["data"]["activeTargets"]
    down = ["%s/%s" % (t["labels"].get("job", "?"), t["labels"].get("instance", "?"))
            for t in ts if t.get("health") != "up"]
    print(len(ts), len(down), " ".join(down))
elif mode == "scalar":
    r = d.get("data", {}).get("result", [])
    print(int(sum(float(x["value"][1]) for x in r)) if r else -1)
elif mode == "strlist":
    print(" ".join(d.get("data", []) or []))
elif mode == "health":
    print(d.get("database", "?"), d.get("version", "?"))
elif mode == "dstypes":
    print(" ".join(sorted(set(x.get("type", "") for x in d))))
elif mode == "search":
    for x in d:
        print("%s\t%s" % (x.get("uid", ""), x.get("title", "")))
elif mode == "panels":
    titles = []
    walk_panels(d.get("dashboard", d).get("panels"), titles)
    missing = [k for k in args if not any(k.lower() in t.lower() for t in titles)]
    print(len(titles))
    print(" ".join(missing))
    print("; ".join(titles))
elif mode == "rules":
    # Fields joined with \x1f so that empty fields survive bash's read.
    for r in d:
        if args[0].lower() not in (r.get("title") or "").lower():
            continue
        ns = (r.get("notification_settings") or {}).get("receiver") or ""
        print("\x1f".join([r.get("title") or "", r.get("noDataState") or "", ns,
                           json.dumps(r.get("labels") or {})]))
elif mode == "contacts":
    for c in d:
        print("%s\t%s" % (c.get("name", ""), c.get("type", "")))
elif mode == "route":
    labels = json.loads(args[0])
    chat = set(args[1:])
    got = sorted(set(receivers_for(d, labels)))
    print(("OK " if chat & set(got) else "NO ") + ",".join(got))
elif mode == "firing":
    key = args[0].lower()
    for g in d.get("data", {}).get("groups", []):
        for r in g.get("rules", []):
            name = r.get("name", "")
            if key in name.lower():
                st = (r.get("state") or "").lower()
                inst = [str(a.get("state", "")).lower() for a in r.get("alerts") or []]
                on = st == "firing" or any(s.startswith("alerting") for s in inst)
                print(("FIRING " if on else "") + "%s=%s" % (name, st or "?"))
EOF
jq_() { python3 -c "$PY" "$@"; }

check_prometheus() {
  local out
  if out=$(http "$PROM_URL/-/ready" 2>&1); then
    pass "$PROM_URL ready"
  else
    fail "$PROM_URL not ready: $out"
    hint "docker compose ps; docker compose logs prometheus"
  fi
}

check_targets() {
  local out total ndown down
  if ! out=$(http "$PROM_URL/api/v1/targets?state=active" 2>&1); then
    fail "cannot read targets: $out"
    return
  fi
  read -r total ndown down < <(jq_ targets <<<"$out")
  if [[ ! $total =~ ^[0-9]+$ ]]; then
    fail "unexpected answer from $PROM_URL/api/v1/targets"
  elif ((total == 0)); then
    fail "Prometheus has no scrape targets"
    hint "scrape_configs in prometheus/prometheus.yml"
  elif ((ndown > 0)); then
    fail "$ndown of $total targets down: $down"
    hint "curl http://<host>:9100/metrics from the Prometheus host; firewall on the target; container networking (localhost inside a container is the container)"
  else
    pass "$total targets, all up"
  fi
}

check_nodes() {
  local out n
  if ! out=$(promq 'count(node_uname_info)' 2>&1); then
    fail "query failed: $out"
    return
  fi
  n=$(jq_ scalar <<<"$out")
  if [[ $n =~ ^[0-9]+$ ]] && ((n >= EXPECTED_NODES)); then
    pass "$n node_exporter instances reporting (expected $EXPECTED_NODES)"
  else
    fail "${n/#-1/0} node_exporter instances reporting, expected $EXPECTED_NODES"
    hint "node_exporter running on every host (systemctl status node_exporter) and listed in prometheus.yml"
  fi
}

check_loki() {
  local out
  if out=$(http "$LOKI_URL/ready" 2>&1) && grep -qi ready <<<"$out"; then
    pass "$LOKI_URL ready"
  else
    fail "$LOKI_URL not ready: $out"
    hint "Loki can take 15 to 30 s after start; then docker compose logs loki"
  fi
}

check_sshlogs() {
  local out n jobs
  if ! out=$(lokiq "sum(count_over_time(${SSH_SELECTOR}[24h]))" 2>&1); then
    fail "query failed: $out"
    return
  fi
  n=$(jq_ scalar <<<"$out")
  if [[ $n =~ ^[0-9]+$ ]] && ((n > 0)); then
    pass "$n lines in the last 24h match $SSH_SELECTOR"
  else
    jobs=$(http "$LOKI_URL/loki/api/v1/label/job/values" 2>/dev/null | jq_ strlist)
    fail "no lines match $SSH_SELECTOR. Loki job labels: ${jobs:-none}"
    hint "log in over ssh once to make some lines; the shipper must set job=\"sshd\" on SSH logs (on journald: the sshd.service unit, ssh.service on Ubuntu)"
  fi
}

check_grafana() {
  local out db ver
  if ! out=$(graf /api/health 2>&1); then
    fail "$GRAFANA_URL: $out"
    return
  fi
  read -r db ver < <(jq_ health <<<"$out")
  if [[ $db == ok ]]; then pass "Grafana $ver, database ok"; else fail "Grafana database: $db"; fi
}

check_datasources() {
  local out types miss=()
  if ! out=$(graf /api/datasources 2>&1); then
    fail "cannot list data sources: $out"
    hint "GRAFANA_AUTH or GRAFANA_TOKEN in monitor.env must have admin rights"
    return
  fi
  types=" $(jq_ dstypes <<<"$out") "
  [[ $types == *" prometheus "* ]] || miss+=(prometheus)
  [[ $types == *" loki "* ]] || miss+=(loki)
  if ((${#miss[@]})); then
    fail "missing data source types: ${miss[*]} (found:${types% })"
    hint "grafana/provisioning/datasources/; the URLs are as seen from the Grafana container"
  else
    pass "prometheus and loki data sources present"
  fi
}

check_dashboard() {
  local out uid title cnt missing titles
  if ! out=$(graf "/api/search?tag=$DASH_TAG&type=dash-db" 2>&1); then
    fail "search failed: $out"
    return
  fi
  IFS=$'\t' read -r uid title < <(jq_ search <<<"$out")
  if [[ -z ${uid:-} ]]; then
    fail "no dashboard tagged '$DASH_TAG'"
    hint "add \"tags\": [\"$DASH_TAG\"] to the dashboard JSON"
    return
  fi
  if ! out=$(graf "/api/dashboards/uid/$uid" 2>&1); then
    fail "cannot read dashboard $uid: $out"
    return
  fi
  local kws
  read -r -a kws <<<"$PANEL_KEYWORDS"
  {
    read -r cnt
    read -r missing
    read -r titles
  } < <(jq_ panels "${kws[@]}" <<<"$out")
  if [[ ! $cnt =~ ^[0-9]+$ ]]; then
    fail "could not read panels of '$title'"
  elif ((cnt < MIN_PANELS)) || [[ -n $missing ]]; then
    fail "'$title' has $cnt panels (need $MIN_PANELS)${missing:+, no panel title mentions: $missing}"
    info "panels: ${titles:-none}"
  else
    pass "'$title': $cnt panels ($titles)"
  fi
}

# Prints the provisioned rules whose title contains RULE_KEYWORD, one per
# line: title, noDataState, receiver set on the rule, labels as JSON,
# separated by \x1f.
ssh_rules() {
  local out
  out=$(graf /api/v1/provisioning/alert-rules 2>&1) || {
    echo "ERR $out"
    return 1
  }
  jq_ rules "$RULE_KEYWORD" <<<"$out"
}

check_alert() {
  local rules title nodata
  if ! rules=$(ssh_rules); then
    fail "cannot list alert rules: ${rules#ERR }"
    return
  fi
  if [[ -z $rules ]]; then
    fail "no alert rule with '$RULE_KEYWORD' in its title"
    hint "build the rule in the UI, then export it into grafana/provisioning/alerting/"
    return
  fi
  IFS=$'\x1f' read -r title nodata _ <<<"$(head -n1 <<<"$rules")"
  pass "rule '$title'"
  if [[ $nodata == NoData || $nodata == Alerting ]]; then
    warn "'$title' has noDataState=$nodata: with no failed logins the query returns no data and you get DatasourceNoData messages; set it to OK"
  fi
}

check_contact() {
  local out name type chat=()
  if ! out=$(graf /api/v1/provisioning/contact-points 2>&1); then
    fail "cannot list contact points: $out"
    return
  fi
  while IFS=$'\t' read -r name type; do
    [[ " $CHAT_TYPES " == *" $type "* ]] && chat+=("$name ($type)")
  done < <(jq_ contacts <<<"$out")
  if ((${#chat[@]})); then
    pass "chat contact points: ${chat[*]}"
  else
    fail "no contact point of type: $CHAT_TYPES"
    hint "keep the webhook URL in monitor.env and reference it from the provisioning file as \$WEBHOOK_URL"
  fi
}

check_policy() {
  local out rules title recv labels name type chat=() res
  if ! out=$(graf /api/v1/provisioning/contact-points 2>&1); then
    fail "cannot list contact points: $out"
    return
  fi
  while IFS=$'\t' read -r name type; do
    [[ " $CHAT_TYPES " == *" $type "* ]] && chat+=("$name")
  done < <(jq_ contacts <<<"$out")
  if ! rules=$(ssh_rules) || [[ -z $rules ]]; then
    fail "no '$RULE_KEYWORD' alert rule to route (see the alert check)"
    return
  fi
  IFS=$'\x1f' read -r title _ recv labels <<<"$(head -n1 <<<"$rules")"
  if [[ -n $recv ]]; then
    if [[ " ${chat[*]} " == *" $recv "* ]]; then
      pass "'$title' sends straight to '$recv' (contact point set on the rule)"
    else
      fail "'$title' sends straight to '$recv', which is not a chat contact point"
    fi
    return
  fi
  if ! out=$(graf /api/v1/provisioning/policies 2>&1); then
    fail "cannot read the notification policy tree: $out"
    return
  fi
  labels=$(python3 -c 'import json,sys; l=json.loads(sys.argv[1] or "{}"); l["alertname"]=sys.argv[2]; print(json.dumps(l))' "$labels" "$title")
  res=$(jq_ route "$labels" "${chat[@]}" <<<"$out")
  if [[ $res == OK* ]]; then
    pass "'$title' reaches ${res#OK } through the notification policies"
  else
    fail "'$title' is routed to ${res#NO }, not to a chat contact point"
    hint "set the default policy's contact point, or add a route matching the rule's labels"
  fi
}

read -r -d '' PROBE <<'EOF'
sshd -T 2>/dev/null | awk '$1 ~ /^(passwordauthentication|permitrootlogin|kbdinteractiveauthentication)$/ { print $1 "=" $2 }'
if command -v fail2ban-client >/dev/null && fail2ban-client status sshd >/dev/null 2>&1; then echo f2b=on; else echo f2b=off; fi
if systemctl is-active --quiet firewalld 2>/dev/null; then echo fw=firewalld
elif command -v ufw >/dev/null && ufw status 2>/dev/null | grep -q 'Status: active'; then echo fw=ufw
elif command -v nft >/dev/null && nft list ruleset 2>/dev/null | grep -q 'policy drop'; then echo fw=nftables
else echo fw=off; fi
ss -Htln 2>/dev/null | awk '{ print "listen=" $4 }'
EOF

as_root_probe() {
  local h=$1
  if [[ $h == local ]]; then
    if ((EUID == 0)); then
      bash -s <<<"$PROBE"
    elif sudo -n true 2>/dev/null; then
      sudo -n bash -s <<<"$PROBE"
    else
      return 2
    fi
  else
    timeout 30 ssh -o BatchMode=yes -o ConnectTimeout=5 "$h" 'sudo -n bash -s' <<<"$PROBE"
  fi
}

# kv KEY TEXT: value of the first KEY=value line in TEXT.
kv() { sed -n "s/^$1=//p" <<<"$2" | head -n1; }

check_hardening() {
  local h out rc pa prl kbd f2b fw open before probs=() good=() ports=()
  for h in $HARDEN_HOSTS; do
    out=$(as_root_probe "$h" 2>&1)
    rc=$?
    if ((rc == 2)); then
      skip "needs root on this host: sudo ./verify.sh hardening"
      return
    fi
    pa=$(kv passwordauthentication "$out")
    prl=$(kv permitrootlogin "$out")
    kbd=$(kv kbdinteractiveauthentication "$out")
    f2b=$(kv f2b "$out")
    fw=$(kv fw "$out")
    if [[ -z $f2b ]]; then
      probs+=("$h: probe failed ($(head -n1 <<<"$out"))")
      continue
    fi
    before=${#probs[@]}
    [[ $pa == no ]] || probs+=("$h: PasswordAuthentication ${pa:-unknown}")
    [[ $kbd == no ]] || probs+=("$h: KbdInteractiveAuthentication ${kbd:-unknown} (PAM can still take a password)")
    [[ $prl == no ]] || probs+=("$h: PermitRootLogin ${prl:-unknown}")
    [[ $f2b == on ]] || probs+=("$h: no fail2ban sshd jail")
    [[ -n $fw && $fw != off ]] || probs+=("$h: no active firewall")
    if ((${#probs[@]} == before)); then good+=("$h ($fw)"); fi
    open=$(sed -n 's/^listen=//p' <<<"$out" | grep -E '^(0\.0\.0\.0|\[::\]|\*):' | sed 's/.*://' | sort -un | tr '\n' ' ')
    ports+=("$h listens on all addresses, ports: ${open% }")
  done
  if ((${#probs[@]})); then
    fail "$(joined "${probs[@]}")"
    hint "sshd -T shows the values in force; a file in /etc/ssh/sshd_config.d/ read earlier (cloud images ship one) overrides sshd_config, first value wins"
  else
    pass "key-only SSH, no root login, fail2ban, firewall on: ${good[*]}"
  fi
  for open in "${ports[@]}"; do info "$open"; done
}

check_fire() {
  local i t0 el c res t_loki="" t_fire=""
  res=$(graf /api/prometheus/grafana/api/v1/rules 2>/dev/null | jq_ firing "$RULE_KEYWORD")
  if grep -q '^FIRING' <<<"$res"; then
    warn "the rule is already firing; wait until it resolves for a clean timing"
  fi
  t0=$(date +%s)
  for ((i = 1; i <= FIRE_ATTEMPTS; i++)); do
    ssh -n -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
      -o PreferredAuthentications=none -o ConnectTimeout=3 -o LogLevel=QUIET \
      "ciuk-intruder-$i@$SSH_TARGET" true >/dev/null 2>&1
  done
  info "sent $FIRE_ATTEMPTS failed logins to $SSH_TARGET, waiting up to ${FIRE_TIMEOUT}s"
  while :; do
    el=$(($(date +%s) - t0))
    if [[ -z $t_loki ]]; then
      c=$(lokiq "sum(count_over_time(${SSH_SELECTOR} |= \"ciuk-intruder\" [15m]))" 2>/dev/null | jq_ scalar)
      if [[ $c =~ ^[0-9]+$ ]] && ((c > 0)); then t_loki=$el; fi
    fi
    if [[ -z $t_fire ]]; then
      res=$(graf /api/prometheus/grafana/api/v1/rules 2>/dev/null | jq_ firing "$RULE_KEYWORD")
      if grep -q '^FIRING' <<<"$res"; then t_fire=$el; fi
    fi
    [[ -n $t_loki && -n $t_fire ]] && break
    ((el >= FIRE_TIMEOUT)) && break
    sleep "$FIRE_POLL"
  done
  if [[ -n $t_fire ]]; then
    pass "alert firing ${t_fire}s after the attempts (Loki had them after ${t_loki:-?}s). Now check the message arrived in your channel."
  elif [[ -n $t_loki ]]; then
    fail "Loki had the attempts after ${t_loki}s, but no '$RULE_KEYWORD' rule fired within ${FIRE_TIMEOUT}s. Rules: ${res:-none found}"
    hint "run the rule's query in Explore: it must match 'Invalid user' lines; check the threshold, the evaluation interval and the pending period"
  else
    fail "the attempts did not reach Loki within ${FIRE_TIMEOUT}s"
    hint "if journalctl -u sshd (ssh on Ubuntu) on $SSH_TARGET shows them, the shipper or its job label is the problem"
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
    printf '%s\n' "${checks[@]}" "${extra[@]}"
    exit 0
    ;;
esac

for cmd in curl python3; do
  command -v "$cmd" >/dev/null || {
    echo "verify.sh needs $cmd" >&2
    exit 2
  }
done

sel=("$@")
((${#sel[@]})) || sel=("${checks[@]}")
for c in "${sel[@]}"; do
  if [[ " ${checks[*]} ${extra[*]} " != *" $c "* ]]; then
    echo "unknown check '$c' (try --list)" >&2
    exit 2
  fi
done

stamp="$(date '+%F %T') on $(hostname -s)"
if [[ ${DRILL_START:-} =~ ^[0-9]+$ ]]; then
  stamp+=", t+$((($(date +%s) - DRILL_START) / 60))m"
fi
echo "drill 2 verify, $stamp"

for c in "${sel[@]}"; do
  cur=$c
  "check_$c"
done

summary="$npass/$((npass + nfail)) passed"
((nwarn)) && summary+=", $nwarn warning(s)"
((nskip)) && summary+=", $nskip skipped"
echo "$summary${failed[*]:+, failing: ${failed[*]}}"
((nfail == 0))
