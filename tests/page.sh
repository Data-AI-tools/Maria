#!/bin/bash
# Plays a session in the page, wrong requests included, and refuses any leak.
# Usage: tests/page.sh valgrind | asan [data.sql]
# With a file, only plays the examples on that file.
set -u
cd "$(dirname "$0")/.."
MODE=${1:-valgrind}
PORT=$((20000 + $$ % 20000))
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export MARIA_HOME="$WORK/home"
D=tests/data
FAILED=0
COUNT=0

if [ "$MODE" = asan ]; then
    hsy build src/main.hsy --emit-c -o "$WORK/maria" || exit 1
    cc -g -O1 -fsanitize=address,undefined -fno-sanitize-recover=undefined -fopenmp-simd -w "$WORK/maria.c" -o "$WORK/maria" -lm -lpthread || exit 1
    export ASAN_OPTIONS=detect_leaks=1:exitcode=99 UBSAN_OPTIONS=exitcode=99
    RUN="$WORK/maria"
else
    hsy build src/main.hsy -o "$WORK/maria" || exit 1
    RUN="valgrind -q --leak-check=full --show-leak-kinds=all --errors-for-leak-kinds=all --error-exitcode=99 $WORK/maria"
fi
$RUN --no-browser --port $PORT >"$WORK/out" 2>&1 &
SERVER=$!

web() { curl -s --noproxy '*' -H 'X-Maria: 1' "$@"; }
for _ in $(seq 50); do web "http://127.0.0.1:$PORT/" >/dev/null && break; sleep 0.2; done

# The text expected in the answer, then what the page asks.
says() {
    COUNT=$((COUNT + 1))
    ANSWER=$(printf '%s' "$2" | web --data-binary @- "http://127.0.0.1:$PORT/ask")
    case "$ANSWER" in *"$1"*) ;; *) FAILED=$((FAILED + 1)); echo "FAILED: “$1” missing from: $ANSWER" ;; esac
}
ask() { python3 -c 'import json,sys; a=sys.argv; print(json.dumps(dict(action=a[1],chain=a[2],dataset=a[3],profile=a[4],value=a[5],files=[dict(name=p.split("/")[-1],text=open(p).read()) for p in a[6:]] or None)))' "$@"; }

# Closes the last tab, then checks that Maria stops without any leak.
finish() {
    leave
    wait $SERVER
    CODE=$?
    [ $CODE -eq 0 ] || { echo "FAILED: code $CODE"; tail -n 40 "$WORK/out"; FAILED=$((FAILED + 1)); }
    echo "page, $MODE: $COUNT requests, $FAILED failure(s)"
    [ $FAILED -eq 0 ]
    exit
}
# A tab is a connection that stays open; leaving is cutting it.
TABS=()
arrive() { curl -sN --noproxy '*' -H 'X-Maria: 1' -X POST "http://127.0.0.1:$PORT/stay" >/dev/null & TABS+=($!); sleep 0.5; }
leave() { kill "${TABS[-1]}"; wait "${TABS[-1]}" 2>/dev/null; unset 'TABS[-1]'; }

if [ -n "${2:-}" ]; then
    arrive
    says "table(s)" "$(ask import "" large "" "" "$2")"
    says "is saved" "$(ask save_chain "" large "" "$(cat examples/rushed-review.json)")"
    says "is saved" "$(ask save_chain "" large "" "$(cat examples/arranged-review.json)")"
    says "ranked" "$(ask rank "Arranged review" large "" 10)"
    finish
fi

says "No data yet" "$(ask data "" "" "" "")"
says "No chain is called" "$(ask rank Easy school "" 10)"
says "is empty" "$(ask import "" empty "" "" /dev/null)"
says "No file" "$(ask import "" school "" "")"
says "2 table" "$(ask import "" school "" "" $D/school/students.csv $D/school/grades.csv)"
says "already exists" "$(ask import "" school "" "" $D/school/students.csv)"
says "No column" "$(ask link "" school grades.student students.nothing)"
says "must be written" "$(ask link "" school grades students.name)"
says "refers to students.name" "$(ask link "" school grades.student students.name)"
says "refers to students.name" "$(ask link "" school grades.judge students.name)"
says "table(s)" "$(ask import "" shop "" "" $D/shop.sql)"
says "No dataset" "$(ask data "" nowhere "" "")"
says "2 table" "$(ask replace "" school "" "" $D/school/students.csv $D/school/grades.csv)"
says "refers to students.name" "$(ask data "" school "" "")"
says '"action":"export"' "$(ask data "" school "" "")"
says "ana,13.9,01/03/2026 10:00" "$(ask export "" school "" "")"
says "students.csv" "$(ask question "" school "" "Can you export my data?")"
says "No dataset" "$(ask export "" nowhere "" "")"
says "Shall I save it" "$(ask propose_chain "" school "" "$(cat $D/easy.json)")"
says "is saved" "$(ask save_chain "" school "" "$(cat $D/easy.json)")"
says "does not describe" "$(ask propose_chain "" school "" "hello")"
says "is saved" "$(ask save_chain "" school "" "$(cat $D/double.json)")"
says "counts twice" "$(ask chain Double school "" "")"
says "will be replaced" "$(ask propose_chain "" school "" "$(cat $D/double.json)")"
says "depend on itself" "$(ask save_chain "" school "" "$(cat $D/loop.json)")"
says "ranked" "$(ask rank Double school "" 10)"
says "is number" "$(ask why Double school ana "")"
says "No table" "$(ask rank Double shop "" 10)"
says "2 things" "$(ask chain Easy school "" "")"
says "out of 8 ranked" "$(ask rank Easy school "" 10)"
says "1 impossible or unreadable row(s), left out" "$(ask rank Easy school "" 10)"
says "is number" "$(ask why Easy school ana "")"
says "No profile" "$(ask why Easy school nobody "")"
says "I need at least 3 yes" "$(ask calibrate Easy school "" "")"
for P in ana bob eve luc; do says "Noted" "$(ask judge Easy school $P yes)"; done
for P in zoe tom max; do says "Noted" "$(ask judge Easy school $P no)"; done
says "Noted" "$(ask judge Easy school lea unsure)"
says "profiles cases of" "$(ask hesitate Easy school "" "")"
says "I suggest" "$(ask calibrate Easy school "" "")"
says "are saved" "$(ask adopt Easy school "" "")"
says "separate your 7" "$(ask suggest Easy school "" "")"
says "is number" "$(ask question Easy school "" "Why ana?")"
says "ranked" "$(ask question Easy school "" "Who stands out?")"
says "local model" "$(ask question Easy school "" "Hello")"

# The model: this tiny test model answers nonsense, only the path matters.
MODEL=$WORK/tiny-model.gguf
python3 -I tests/tiny_model.py "$MODEL" || FAILED=$((FAILED + 1))
says "No local model" "$(ask options "" "" "" "")"
says "tiny-model.gguf" "$(ask browse "" "" "" "$WORK")"
says "Cannot read" "$(ask browse "" "" "" "$PWD/nowhere")"
says "does not exist" "$(ask choose_model "" "" "" "$PWD/$D/missing.gguf")"
says "This model" "$(ask choose_model "" "" "" "$PWD/$D/easy.json")"
says "I need a local model" "$(ask wish "" school "" "Late payments")"
says "Choose a local model" "$(ask draft "" school "" "$(printf 'Late payments\ntoo late')")"
says "The local model is tiny-model.gguf" "$(ask choose_model "" "" "" "$MODEL")"
says "The local model is tiny-model.gguf" "$(ask choose_model "" "" "" "$MODEL")"
says "The local model is" "$(ask options "" "" "" "")"
says "" "$(ask question Easy school "" "Which students stand apart?")"
says "" "$(ask question Easy school "" "$(printf 'word %.0s' $(seq 500))")"
says "" "$(ask question "" school "" "Hello")"
says "Rank the profiles instead" "$(ask wish Easy school "" "I want to spot the judges who are too kind")"
says "“Late payments”. How do you recognize it?" "$(ask wish "" school "" "I want to spot late payments")"
says "Tell me who or what" "$(ask wish "" school "" "")"
says "Import your data first" "$(ask wish "" "" "" "")"
says "" "$(ask draft Easy school "" "$(printf 'I want to spot easy judges\ntoo short, always the same evaluators')")"
says "" "$(ask draft "" school "" "$(printf '\nwhat can I say?')")"
says "Go ahead" "$(ask draft "" school "" "$(printf 'easy judges\nthe marks are high\nyes')")"
says "Tell me who or what" "$(ask draft "" school "" "$(printf '\nno')")"
says "asy judges” looks at" "$(ask draft "" school "" "$(printf 'easy judges\nthe marks are high\nthat is all')")"
says "Give me the numbers" "$(ask draft "" school "" "$(printf 'easy judges\nno')")"
says "\"text\":\"1. " "$(ask draft "" school "" "$(printf 'easy judges\nno, do you have any idea ?')")"
says "a few more ideas" "$(ask draft "" school 2 "$(printf 'easy judges\nany other ideas?')")"
says "all the ideas" "$(ask draft "" school 900 "$(printf 'easy judges\nany other ideas?')")"
says "I will look at this" "$(ask draft "" school 3 "$(printf 'easy judges\n1 and 3, the marks are high')")"
says "ideas 1 to 3 so far" "$(ask draft "" school 3 "$(printf 'easy judges\n9')")"
DRAFT=$(cat $D/draft.json)
says "Other direction" "$(ask edited "" school "" "$DRAFT")"
says "Which measure for “too short”" "$(ask measures "" school 1 "$DRAFT")"
says "no longer exists" "$(ask measures "" school 7 "$DRAFT")"
says '"action":"review"' "$(ask edited "" school "" "$DRAFT")"
says "What should I change" "$(ask review "" school "" "$(printf '%s\nno' "$(tr -d '\n' <<<"$DRAFT")")")"
says "" "$(ask review "" school "" "$(printf '%s\nthe marks are high' "$(tr -d '\n' <<<"$DRAFT")")")"
says "" "$(ask review "" school "" "$(printf '%s\nwhat do you mean?' "$(tr -d '\n' <<<"$DRAFT")")")"
says "say yes and I save it" "$(ask review "" school "" "$(printf '%s\ngive me ideas' "$(tr -d '\n' <<<"$DRAFT")")")"
says "Shall I save it" "$(ask review "" school 2 "$(printf '%s\n1' "$(tr -d '\n' <<<"$DRAFT")")")"
says "is saved" "$(ask review "" school "" "$(printf '%s\nyes' "$(tr -d '\n' <<<"$DRAFT")")")"
says "does not describe" "$(ask review "" school "" "$(printf 'hello\nyes')")"
says "missing" '{"action":"rank"}'
says "" "not JSON"
says "Turn night mode off" "$(ask night "" "" "" on)"
case "$(web -X POST "http://127.0.0.1:$PORT/home")" in *'"night":true'*|*'"night": true'*) ;; *) echo "FAILED: the page is not black"; FAILED=$((FAILED + 1)) ;; esac
says "The local model is tiny-model.gguf" "$(ask choose_model "" "" "" "$MODEL")"
says "Turn night mode off" "$(ask options "" "" "" "")"
says "Turn night mode on" "$(ask night "" "" "" off)"
says "Nothing was changed" "$(ask cancel "" "" "" "")"

# Another web page, another site name and a silent connection get nothing.
[ "$(curl -s --noproxy '*' -X POST "http://127.0.0.1:$PORT/home")" = "Refused." ] || { echo "FAILED: foreign request accepted"; FAILED=$((FAILED + 1)); }
[ "$(web -H 'Host: elsewhere.example' "http://127.0.0.1:$PORT/")" = "Refused." ] || { echo "FAILED: other site accepted"; FAILED=$((FAILED + 1)); }
exec 3<>/dev/tcp/127.0.0.1/$PORT
case "$(web -X POST "http://127.0.0.1:$PORT/home")" in *Easy*) ;; *) echo "FAILED: the page is blocked"; FAILED=$((FAILED + 1)) ;; esac
printf 'POST /ask HTTP/1.1\r\nHost: 127.0.0.1:%s\r\nX-Maria: 1\r\nContent-Length: 50\r\n\r\ncut' $PORT >&3
exec 3>&-

# Reloading a tab or closing one of two changes nothing; closing the last one stops Maria.
arrive; arrive; leave; leave; sleep 2; arrive
sleep 12
web "http://127.0.0.1:$PORT/" >/dev/null || { echo "FAILED: stopped while a tab is open"; FAILED=$((FAILED + 1)); }
finish
