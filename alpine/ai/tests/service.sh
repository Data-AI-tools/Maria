#!/bin/bash
# Has Maria use a model held by the other program, both under valgrind, and refuses any leak.
# Usage: alpine/ai/tests/service.sh; needs python3 and valgrind.
set -u
cd "$(dirname "$0")/../../.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PORT=$((20000 + $$ % 20000)); AI_PORT=$((PORT + 1))
export MARIA_HOME="$WORK/home" MARIA_AI="http://127.0.0.1:$AI_PORT"
FAILED=0
GRIND="valgrind -q --leak-check=full --errors-for-leak-kinds=definite,indirect --show-leak-kinds=definite,indirect"

hsy build src/main.hsy -o "$WORK/maria" && (cd alpine/ai && hsy build src/main.hsy -o "$WORK/ai") || exit 1
python3 -I tests/tiny_model.py "$WORK/later.gguf" || exit 1

web() { curl -s --noproxy '*' "$@"; }
# What is checked, the text expected, then the text obtained.
says() { case "$3" in *"$2"*) ;; *) FAILED=$((FAILED + 1)); echo "FAILED, $1: “$2” missing from: $3" ;; esac; }
ask() { python3 -c 'import json,sys; a=sys.argv; print(json.dumps(dict(action=a[1],chain="",dataset="",profile="",value=a[2],files=None)))' "$@" | web -H 'X-Maria: 1' --data-binary @- "http://127.0.0.1:$PORT/ask"; }
home() { web -H 'X-Maria: 1' -X POST "http://127.0.0.1:$PORT/home"; }
there() { web "$@"; }
until_says() { for _ in $(seq 100); do case "$(eval "$2")" in *"$1"*) return ;; esac; sleep 0.3; done; FAILED=$((FAILED + 1)); echo "FAILED: “$1” never came from: $2"; }

$GRIND "$WORK/ai" "$WORK/model.gguf" "$WORK/readings" --port $AI_PORT >"$WORK/ai.out" 2>&1 &
AI=$!
until_says '"ready"' "there $MARIA_AI/health"
says "no model yet" '"ready":false' "$(there "$MARIA_AI/health" | tr -d ' ')"

$GRIND --error-exitcode=99 "$WORK/maria" --no-browser --port $PORT >"$WORK/maria.out" 2>&1 &
MARIA=$!
until_says "Maria" "web http://127.0.0.1:$PORT/"
curl -sN --noproxy '*' -H 'X-Maria: 1' -X POST "http://127.0.0.1:$PORT/stay" >/dev/null &
TAB=$!
sleep 3
says "waiting for the model" '"preparing":true' "$(home | tr -d ' ')"
says "a question too early" "still getting ready" "$(ask question "Hello")"
says "the menu" "The model answers from" "$(ask options "")"
says "a model is not chosen here" "chosen where it runs" "$(ask choose_model "$WORK/later.gguf")"

mv "$WORK/later.gguf" "$WORK/model.gguf"
until_says '"preparing":false' "home | tr -d ' '"
# The rules of Maria are too long for this tiny model, which reads letter by letter: Maria must say so.
says "a question" "could not read your sentence" "$(ask question "Hello")"
SHORT='{"owner":"maria","name":"small","rules":"score or duration: ","words":["score","duration"],"short":true,"text":"what is the score"}'
says "short rules" '"ready":true,"position":0,"problem":""' "$(there -d "$SHORT" "$MARIA_AI/read" | tr -d ' ')"
FIRST=$(there -d "$SHORT" "$MARIA_AI/sort")
says "a text sorted" '"problem":""' "$(tr -d ' ' <<<"$FIRST")"
there -d "${SHORT/maria/joseph}" "$MARIA_AI/sort" >/dev/null
says "the same answer after another tool" "$FIRST" "$(there -d "$SHORT" "$MARIA_AI/sort")"
[ "$(ls "$WORK/readings" | grep -c -e '^maria-small-' -e '^joseph-small-')" = 2 ] || { FAILED=$((FAILED + 1)); echo "FAILED: the readings are $(ls "$WORK/readings")"; }
ask night on >/dev/null
grep -q http "$MARIA_HOME/options.json" && { FAILED=$((FAILED + 1)); echo "FAILED: the address was saved"; }

says "another path" "Nothing here" "$(there "$MARIA_AI/elsewhere")"
says "not JSON" '"problem"' "$(there -d hello "$MARIA_AI/sort")"
says "a strange name" "small letters" "$(there -d '{"owner":"../x","name":"a","rules":"r","words":["a","b"],"short":true,"text":"t"}' "$MARIA_AI/sort")"
says "no word" "options" "$(there -d '{"owner":"x","name":"a","rules":"r","words":[],"short":true,"text":"t"}' "$MARIA_AI/sort")"

kill $AI; wait $AI 2>/dev/null
grep -q "definitely lost\|Invalid\|uninitialised" "$WORK/ai.out" && { FAILED=$((FAILED + 1)); cat "$WORK/ai.out"; }
says "the model is gone" "is not answering" "$(ask question "Hello")"
kill $TAB
wait $MARIA; CODE=$?
[ $CODE = 0 ] || { FAILED=$((FAILED + 1)); echo "FAILED: Maria ended with $CODE"; tail -n 40 "$WORK/maria.out"; }
echo "a model held elsewhere: $FAILED failure(s)"
[ $FAILED = 0 ]
