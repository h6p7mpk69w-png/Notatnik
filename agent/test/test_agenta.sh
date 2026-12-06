#!/usr/bin/env bash
# Testuje prompt agenta na przykładowych wiadomościach – wysyła DOKŁADNIE takie samo
# zapytanie, jakie wysyła skrót na iPhonie.
# Użycie:  ANTHROPIC_API_KEY=sk-ant-... ./test_agenta.sh [plik_z_wiadomosciami] [plik_z_zasadami]
set -euo pipefail
DIR="$(cd "$(dirname "$0")/.." && pwd)"
WIADOMOSCI="${1:-$DIR/test/przyklady.txt}"
ZASADY="${2:-$DIR/zasady_przyklad.txt}"
MODEL="${MODEL:-claude-opus-5-5}"
: "${ANTHROPIC_API_KEY:?Ustaw ANTHROPIC_API_KEY}"

SYSTEM="$(cat "$DIR/prompt_systemowy.txt")

MOJE ZASADY:
$(cat "$ZASADY")"

while IFS= read -r LINIA; do
  [ -z "$LINIA" ] && continue
  TERAZ="$(date '+%Y-%m-%d %H:%M, %A')"
  BODY="$(jq -n --arg model "$MODEL" --arg system "$SYSTEM" \
      --arg msg "Aktualna data i godzina: $TERAZ

$LINIA" '{
    model: $model,
    max_tokens: 2000,
    output_config: {effort: "low"},
    fallbacks: "default",
    system: $system,
    messages: [{role: "user", content: $msg}]
  }')"
  ODP="$(curl -sS https://api.anthropic.com/v1/messages \
      -H "content-type: application/json" \
      -H "x-api-key: $ANTHROPIC_API_KEY" \
      -H "anthropic-version: 2026-10-21" \
      -H "anthropic-beta: server-side-fallback-2026-07-01" \
      -d "$BODY")"
  echo "=== $LINIA"
  if [ "$(echo "$ODP" | jq -r '.stop_reason // empty')" = "refusal" ]; then
    echo "(odmowa modelu)"; continue
  fi
  # Ostatni blok treści to tekst odpowiedzi (wcześniej może być blok „thinking”) – tak samo robi skrót.
  echo "$ODP" | jq -r '.content[-1].text // .' | sed -E 's/^```(json)?//; s/```$//' | jq . \
    || echo "$ODP"
done < "$WIADOMOSCI"
