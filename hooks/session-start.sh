#!/bin/sh
# SessionStart: inject rules/orchestration.md as additionalContext (always-on rules,
# which plugins cannot otherwise install). Needs node or python3; silently no-ops otherwise.
ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}"
RULES="$ROOT/rules/orchestration.md"
PATHS="
## Maestro paths

- Agent rules template (RULES): $ROOT/rules/agent-rules.md
- Gated commit (COMMIT): $ROOT/scripts/safe-commit.sh
"
[ -f "$RULES" ] || exit 0
if command -v node >/dev/null 2>&1; then
  node -e 'const t=require("fs").readFileSync(process.argv[1],"utf8")+process.argv[2];process.stdout.write(JSON.stringify({hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:t}}))' "$RULES" "$PATHS"
elif command -v python3 >/dev/null 2>&1; then
  python3 -I -c 'import json,sys;print(json.dumps({"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":open(sys.argv[1],encoding="utf-8").read()+sys.argv[2]}}))' "$RULES" "$PATHS"
fi
exit 0
