#!/usr/bin/env bash
# blue-agent key switch v6. Runs in Termux on any phone with Railway logged in. Puts the pasted Anthropic key on the blue-agent runner,
# deploys the newest runner code; every agent plays on its own schedule after that.
set -e
# Termux needs the resolv.conf bind or Railway cannot look up its own servers
RW="$(command -v railway)"
if [ -n "$PREFIX" ] && command -v proot >/dev/null; then railway(){ proot -b "$PREFIX/etc/resolv.conf:/etc/resolv.conf" "$RW" "$@"; }; fi
SERVICE="blue-agent-api"
ROOT="$HOME/blue-agent"
[ -d "$ROOT/.git" ] || ROOT="$HOME/blue-agent-runner"
[ -d "$ROOT/.git" ] || { gh repo clone sudosilo/blue-agent "$HOME/blue-agent" -- -q; ROOT="$HOME/blue-agent"; }
git -C "$ROOT" pull -q --ff-only
cd "$ROOT"
railway link --project blue-agent --service "$SERVICE" --environment production >/dev/null
echo ""
read -rsp "Paste the Anthropic API key for the runner and press enter: " AK
echo ""
AK="$(printf '%s' "$AK" | tr -d '[:space:]')"
case "$AK" in sk-ant-*) ;; *) echo "That is not an Anthropic API key. It starts with sk-ant. Run this script again."; exit 1;; esac
railway variables --service "$SERVICE" --set "ANTHROPIC_API_KEY=$AK" >/dev/null
cd "$ROOT"
railway up --service "$SERVICE" --ci
API=$(railway domain list --service "$SERVICE" --json 2>/dev/null | grep -o '[a-z0-9-]*\.up\.railway\.app' | head -1 || true)
[ -n "$API" ] || API=$(railway domain --port 8080 --service "$SERVICE" --json 2>/dev/null | grep -o '[a-z0-9-]*\.up\.railway\.app' | head -1 || true)
for i in $(seq 1 30); do
  if curl -fs --max-time 10 "https://$API/health" | grep -q "\"anthropicKeyEndsWith\":\"${AK: -4}\""; then break; fi
  echo "waiting for the runner to come up with the new key..."
  sleep 10
done
echo ""
echo "The runner now bills the key ending in ${AK: -4}"
echo "SAVE THIS runner key ending: ${AK: -4}"
echo "Cobalt plays its next turn at its next scheduled hour and lands on the test bed a few minutes later."
echo "ALL SET"
