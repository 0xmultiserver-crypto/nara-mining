#!/bin/bash
# NARA HYBRID SPEED MODE - SINGLE WALLET

export NODE_NO_WARNINGS=1
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy

# Load configuration files
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load secrets (.env) - API keys, etc
if [ -f "$SCRIPT_DIR/.env" ]; then
    set -a
    source "$SCRIPT_DIR/.env"
    set +a
fi

# Load wallet config (config) - paths, non-sensitive
if [ -f "$SCRIPT_DIR/config" ]; then
    set -a
    source "$SCRIPT_DIR/config"
    set +a
fi

# Validate ALL required vars loaded from .env
if [ -z "$FWK" ]; then
    echo "ERROR: FWK (API key) not set. Define in .env file"
    exit 1
fi

if [ -z "$MODEL" ]; then
    echo "ERROR: MODEL not set. Define in .env file"
    exit 1
fi

if [ -z "$URL" ]; then
    echo "ERROR: URL not set. Define in .env file"
    exit 1
fi

# Validate W1 wallet path loaded from config
if [ -z "$W1" ]; then
    echo "ERROR: W1 not set. Define in config file"
    exit 1
fi

# Validate CLI and LOG paths
if [ -z "$CLI" ]; then
    echo "ERROR: CLI not set. Define in config file"
    exit 1
fi

if [ -z "$LOG" ]; then
    echo "ERROR: LOG not set. Define in config file"
    exit 1
fi
LAST=""

log() {
    echo "$(date '+%H:%M:%S') | $1" | tee -a $LOG
}

clean_answer() {
    local a="$1"
    local q="$2"

    a=$(echo "$a" | sed 's/\$//g')
    a=$(echo "$a" | sed 's/\\n.*//')
    a=$(echo "$a" | sed 's/Q:.*//;s/Question:.*//;s/Answer:.*//')
    
    # Bolehkan huruf, angka, spasi, kutip tunggal ('), strip (-), dan titik (.)
    a=$(echo "$a" | sed "s/[^a-zA-Z0-9 '.-]//g")
    
    a=$(echo "$a" | tr -s ' ')
    a=$(echo "$a" | sed 's/^ *//;s/ *$//')

    # FIX 1: CEK MCQ DULUAN
    if echo "$q" | grep -qE "A\\.|B\\.|C\\.|D\\."; then
        letter=$(echo "$a" | grep -oE "[A-D]" | head -1)
        [ -z "$letter" ] && letter="A"
        echo "$letter"
        return
    fi

    # FIX 2: PRIORITAS ANGKA
    num=$(echo "$a" | grep -oE '[0-9]+(\.[0-9]+)?')
    if [ -n "$num" ]; then
        echo "$num"
        return
    fi

    # ?? FIX 3: AMBIL MAX 4 KATA JAWABAN TEKS
    a=$(echo "$a" | awk '{print $1, $2, $3, $4}' | xargs)

    # FIX 4: HAPUS TITIK ATAU STRIP DI AKHIR KALIMAT
    a=$(echo "$a" | sed 's/[.-]*$//')

    # Kalau kosong, paksa jawab A
    [ -z "$a" ] && a="A"

    echo "$a"
}

get_ai() {
    local q="$1"

    # ?? FIX: Rule diubah jadi max 4 words
    local prompt="Answer STRICTLY with ONE final answer.
Rules:
- MUST be in ENGLISH
- Only ONE answer
- No explanation
- No repetition
- If number -> only number
- If MCQ -> A/B/C/D only
- If text -> max 4 words

Q: $q
Final:"

    local json_prompt=$(echo "$prompt" | sed 's/"/\\"/g' | tr '\n' ' ')

    local r=$(curl -s -m 15 "$URL" \
      -H "Authorization: Bearer $FWK" \
      -H "Content-Type: application/json" \
      -d "{
        \"model\": \"$MODEL\",
        \"prompt\": \"$json_prompt\",
        \"max_tokens\": 15,
        \"temperature\": 0.05,
        \"frequency_penalty\": 1.5,
        \"presence_penalty\": 1.0,
        \"stop\": [\"\\n\",\"Q:\",\"Final:\"]
      }")

    local raw=$(echo "$r" | jq -r '.choices[0].text' 2>/dev/null)
    local clean=$(clean_answer "$raw" "$q")

    clean=$(echo "$clean" | xargs)
    [ -z "$clean" ] && clean="A"

    echo "$raw|$clean"
}

submit_and_log() {
    local answer="$1"

    RES=$($CLI --wallet "$W1" quest answer "$answer" 2>&1)

    if echo "$RES" | grep -qi "correct"; then
        STATUS="? CORRECT"
    elif echo "$RES" | grep -qi "wrong"; then
        STATUS="? WRONG"
    else
        STATUS="? UNKNOWN"
    fi

    ALL_NUMS=$(echo "$RES" | grep -oE '[0-9]+(\.[0-9]+)?')
    SLOT_POS=$(echo "$ALL_NUMS" | sed -n '1p')
    REWARD_AMT=$(echo "$ALL_NUMS" | sed -n '2p')

    [ -z "$SLOT_POS" ] && SLOT_POS="-"
    [ -z "$REWARD_AMT" ] && REWARD_AMT="-"

    log "WALLET:$(basename "$W1") | $STATUS | SLOT: $SLOT_POS | REWARD: $REWARD_AMT"
}

log "=== START SPEED MODE BOT (1 WALLET) ==="

while true; do
    RAW=$($CLI --wallet $W1 quest get --json 2>&1 | tail -20)
    JSON=$(echo "$RAW" | tr '\n' ' ')

    R=$(echo "$JSON" | grep -o '"round"[^"]*"[0-9]*"' | grep -o '[0-9]*' | head -1)
    Q=$(echo "$JSON" | grep -oP '"question":\s*"[^"]+"' | head -1 | sed 's/"question":\s*"//;s/"$//')
    S=$(echo "$JSON" | grep -o '"remainingRewardSlots"[^0-9]*[0-9]*' | grep -o '[0-9]*' | head -1)
    C=$(echo "$JSON" | grep -o '"freeCredits"[^0-9]*[0-9]*' | grep -o '[0-9]*' | head -1)

    [ -z "$R" ] && sleep 2 && continue
    [ -z "$Q" ] && sleep 2 && continue
    [ "$R" = "$LAST" ] && sleep 1 && continue

    LAST="$R"

    if [ -z "$C" ] || [ "$C" -eq 0 ]; then
        log "R:$R | SKIP - NO CREDIT"
        sleep 3
        continue
    fi

    if [ -z "$S" ] || [ "$S" -eq 0 ]; then
        log "R:$R | SKIP - NO SLOT"
        sleep 3
        continue
    fi

    START=$(date +%s%3N)

    RES=$(get_ai "$Q")
    RAW_ANS=$(echo "$RES" | cut -d'|' -f1)
    FINAL_ANS=$(echo "$RES" | cut -d'|' -f2)

    END=$(date +%s%3N)
    DIFF=$((END-START))

    log "=============================="
    log "ROUND: $R"
    log "SLOTS: $S | CREDIT: $C"
    log "QUESTION: $Q"
    log "AI RAW: $RAW_ANS"
    log "FINAL ANSWER: $FINAL_ANS"
    log "AI TIME: ${DIFF}ms"

    submit_and_log "$FINAL_ANS"

    sleep 1
done
