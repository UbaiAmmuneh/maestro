#!/bin/sh
# Maestro gated commit: checks machine load and free memory in the same process,
# right before committing, then runs a normal hooked `git commit`.
# Usage (inside the repo/worktree):  sh safe-commit.sh -F msgfile [other git commit args]
# Env:
#   MAESTRO_MIN_FREE_MEM  minimum free memory, percent (default 40)
#   MAESTRO_MAX_LOAD      maximum 1-minute load average (default 2 x CPU count)
# Exit 3 = a gate failed or could not be measured (fails closed); nothing is committed.
# Exit 4 = a hook bypass was requested; nothing is committed.
# Refuse hook bypass, including -n inside a short-flag cluster (e.g. -an). In a
# cluster, everything after a value-taking flag (m F C c t) is that flag's value;
# if the cluster ends on one, the next argument is the value and is skipped.
skip=0
for a in "$@"; do
  if [ "$skip" = 1 ]; then skip=0; continue; fi
  case "$a" in
    --no-verify|--no-verify=*) echo "[safe-commit] refusing: hook bypass ($a)"; exit 4 ;;
    --) break ;;
    --*=*) ;;
    --message|--file|--reuse-message|--reedit-message|--template|--author|--date|--cleanup|--fixup|--squash|--trailer|--pathspec-from-file) skip=1 ;;
    --*) ;;
    -?*)
      flags=${a#-}
      while [ -n "$flags" ]; do
        c=${flags%"${flags#?}"}; flags=${flags#?}
        case "$c" in
          n) echo "[safe-commit] refusing: hook bypass ($a)"; exit 4 ;;
          m|F|C|c|t) [ -z "$flags" ] && skip=1; break ;;
        esac
      done ;;
  esac
done
if [ "${HUSKY:-}" = "0" ]; then echo "[safe-commit] refusing: HUSKY=0 disables hooks"; exit 4; fi

cpus=$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)
min_mem=${MAESTRO_MIN_FREE_MEM:-40}
max_load=${MAESTRO_MAX_LOAD:-$((cpus * 2))}

if [ -r /proc/meminfo ]; then
  mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{if(t>0) printf "%d", a*100/t}' /proc/meminfo)
elif command -v memory_pressure >/dev/null 2>&1; then
  mem=$(memory_pressure 2>/dev/null | awk -F': ' '/free percentage/{gsub("%","",$2); printf "%d", $2}')
fi
if [ -r /proc/loadavg ]; then
  load=$(awk '{print $1}' /proc/loadavg)
else
  load=$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}')
fi

echo "[safe-commit] $(date '+%F %T') mem_free=${mem:-?}% (min ${min_mem}) load1=${load:-?} (max ${max_load})"
case "$mem" in ''|*[!0-9]*) echo "[safe-commit] GATE FAILED - free memory unmeasurable, not committing"; exit 3 ;; esac
[ -n "$load" ] || { echo "[safe-commit] GATE FAILED - load unmeasurable, not committing"; exit 3; }
if [ "$mem" -lt "$min_mem" ] || awk -v l="$load" -v m="$max_load" 'BEGIN{exit !(l >= m)}'; then
  echo "[safe-commit] GATE FAILED - not committing; wait and retry"; exit 3
fi
exec git commit "$@"
