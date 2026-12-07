#!/bin/sh
# Maestro self-tests: hook JSON output + guard decisions. Run: sh tests/run.sh
cd "$(dirname "$0")/.." || exit 1
ROOT=$(pwd); export CLAUDE_PLUGIN_ROOT="$ROOT"
pass=0; fail=0
ok()  { pass=$((pass+1)); echo "PASS  $1"; }
bad() { fail=$((fail+1)); echo "FAIL  $1"; }

# 1. SessionStart emits valid JSON carrying the rules
out=$(sh hooks/session-start.sh)
printf "%s" "$out" | node -e 'let r="";process.stdin.on("data",c=>r+=c).on("end",()=>{const j=JSON.parse(r);process.exit(j.hookSpecificOutput.hookEventName==="SessionStart"&&j.hookSpecificOutput.additionalContext.includes("maestro:builder")?0:1)})' \
  && ok "session-start emits valid JSON with rules" || bad "session-start JSON"

guard() { printf "%s" "$1" | node hooks/orchestrator-guard.js; }
denied() { guard "$1" | grep -q '"permissionDecision":"deny"'; }
BIG=$(node -e 'process.stdout.write(JSON.stringify(Array(60).fill("x").join("\n")))')

# 2. Fable session, large project Write -> deny
denied "{\"model\":\"claude-fable-5-2\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"/tmp/proj/a.ts\",\"content\":$BIG}}" \
  && ok "fable: 60-line Write denied" || bad "fable: 60-line Write denied"
# 3. Opus session, same Write -> allow
denied "{\"model\":\"claude-opus-5-5\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"/tmp/proj/a.ts\",\"content\":$BIG}}" \
  && bad "opus: Write allowed" || ok "opus: Write allowed"
# 4. Subagent (agent_id) on Fable -> allow
denied "{\"agent_id\":\"x\",\"model\":\"claude-fable-5-2\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"/tmp/proj/a.ts\",\"content\":$BIG}}" \
  && bad "subagent: Write allowed" || ok "subagent: Write allowed"
# 5. Fable dispatching built-in Explore -> deny; maestro:scout -> allow
denied '{"model":"claude-fable-5-2","tool_name":"Agent","tool_input":{"subagent_type":"Explore"}}' \
  && ok "fable: Explore denied" || bad "fable: Explore denied"
denied '{"model":"claude-fable-5-2","tool_name":"Agent","tool_input":{"subagent_type":"maestro:scout"}}' \
  && bad "fable: maestro:scout allowed" || ok "fable: maestro:scout allowed"
# 6. Fable bash redirect into project -> deny; to /dev/null -> allow
denied '{"model":"claude-fable-5-2","cwd":"/tmp/proj","tool_name":"Bash","tool_input":{"command":"echo hi > src/a.ts"}}' \
  && ok "fable: bash redirect denied" || bad "fable: bash redirect denied"
denied '{"model":"claude-fable-5-2","cwd":"/tmp/proj","tool_name":"Bash","tool_input":{"command":"npm test > /dev/null"}}' \
  && bad "fable: /dev/null allowed" || ok "fable: /dev/null allowed"
# 7. Fable small MultiEdit fine; big MultiEdit denied
denied "{\"model\":\"claude-fable-5-2\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"MultiEdit\",\"tool_input\":{\"file_path\":\"/tmp/proj/a.ts\",\"edits\":[{\"new_string\":$BIG}]}}" \
  && ok "fable: big MultiEdit denied" || bad "fable: big MultiEdit denied"

# 8. Fable Write to .claude/maestro state (long-run tracker) -> allow
denied "{\"model\":\"claude-fable-5-2\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"/tmp/proj/.claude/maestro/tracker.md\",\"content\":$BIG}}" \
  && bad "fable: .claude/maestro state allowed" || ok "fable: .claude/maestro state allowed"
# 9. CLAUDE_CONFIG_DIR is honoured as the exempt config dir
CLAUDE_CONFIG_DIR=/tmp/altcfg denied "{\"model\":\"claude-fable-5-2\",\"cwd\":\"/tmp/proj\",\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"/tmp/altcfg/notes.md\",\"content\":$BIG}}" \
  && bad "fable: CLAUDE_CONFIG_DIR exempt" || ok "fable: CLAUDE_CONFIG_DIR exempt"
# 10. session-start advertises the rules template and commit script paths
sh hooks/session-start.sh | grep -q 'scripts/safe-commit.sh' && ok "session-start lists Maestro paths" || bad "session-start lists Maestro paths"
# 11. safe-commit refuses hook bypass and fails closed on the gate, committing nothing
# Run in a throwaway repo so a gate bug can never commit to this one.
SC="$ROOT/scripts/safe-commit.sh"; TMPR=$(mktemp -d); git -C "$TMPR" init -q; touch "$TMPR/f"; git -C "$TMPR" add f
for args in "--no-verify -m x" "-n -m x" "-an -m x" "-anm x"; do
  (cd "$TMPR" && sh "$SC" $args >/dev/null 2>&1); [ $? -eq 4 ] && ok "safe-commit refuses: $args" || bad "safe-commit refuses: $args"
done
(cd "$TMPR" && MAESTRO_MIN_FREE_MEM=101 sh "$SC" -m x >/dev/null 2>&1); [ $? -eq 3 ] && ok "safe-commit gate fails closed" || bad "safe-commit gate fails closed"
(cd "$TMPR" && MAESTRO_MIN_FREE_MEM=0 MAESTRO_MAX_LOAD=100000 sh "$SC" -m "-n is just message text" >/dev/null 2>&1); [ $? -eq 0 ] && ok "safe-commit: -n inside -m value is not a bypass" || bad "safe-commit: -n inside -m value is not a bypass"
[ "$(git -C "$TMPR" rev-list --count HEAD 2>/dev/null)" = "1" ] && ok "safe-commit committed exactly once" || bad "safe-commit committed exactly once"
command rm -rf "$TMPR"

echo "---- $pass passed, $fail failed"; [ "$fail" -eq 0 ]
