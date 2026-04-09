# NARA Mining Bot

Script mining otomatis untuk NARA PoMI (Proof of Meaningful Interaction) menggunakan AI untuk jawab quest.

## Struktur File

```
mining-nara/
├── nara.sh       # Script utama (JANGAN EDIT - udah bener)
├── .env          # API keys & secrets (WAJIB EDIT - isi API key lo!)
├── config        # Wallet paths & settings (WAJIB EDIT - sesuaiin path!)
└── README.md     # Ini file yang lo baca
```

## ⚠️ APA YANG HARUS DIUBAH

### **File 1: .env (WAJIB EDIT!)**

Isi 3 baris ini dengan data lo sendiri:

| Variable | Apa itu | Contoh/Format |
|----------|---------|---------------|
| `FWK` | API key Fireworks AI | `fw_xxxxxxxxxxxxxxxxxxxxxxxxx` |
| `MODEL` | Model AI yang dipake | `accounts/fireworks/models/kimi-k2p5` |
| `URL` | Endpoint API Fireworks | `https://api.fireworks.ai/inference/v1/completions` |

**Cara dapetin FWK (API Key):**
1. Buka https://fireworks.ai
2. Login/signup
3. Go to "API Keys" → Create New Key
4. Copy keynya, paste ke `.env`

**Contoh file .env yang bener:**
```bash
# Fireworks AI Settings
FWK=fw_xxxxxxxxxxxxxxxxxxxxxxxxx    <-- GANTI INI
MODEL=accounts/fireworks/models/kimi-k2p5
URL=https://api.fireworks.ai/inference/v1/completions
```

---

### **File 2: config (WAJIB EDIT!)**

Sesuaiin 3 path ini sama environment VPS lo:

| Variable | Apa itu | Cara Cek |
|----------|---------|----------|
| `CLI` | Path ke naracli | `which naracli` atau `find / -name "naracli" 2>/dev/null` |
| `LOG` | File log output | Bebas, contoh: `/home/ubuntu/nara.log` |
| `W1` | Path wallet.json | `ls ~/.config/nara/*.json` |

**Cek path naracli:**
```bash
which naracli
# Kalo gak keluar, coba:
find / -name "naracli" -type f 2>/dev/null
```

**Cek wallet path:**
```bash
# Cek wallet NARA:
ls ~/.config/nara/
# Atau:
find /home -name "*.json" -path "*/nara/*" 2>/dev/null
find /root -name "*.json" -path "*/nara/*" 2>/dev/null
```

**Contoh file config yang bener:**
```bash
# CLI Path (WAJIB SESUAIIN!)
CLI=/home/ubuntu/node_modules/.bin/naracli    <-- GANTI INI kalo naracli di tempat lain

# Log Path (boleh apapun)
LOG=/home/ubuntu/nara_pro.log                <-- GANTI INI kalo mau log di tempat lain

# SINGLE WALLET PATH (WAJIB SESUAIIN!)
W1=/home/ubuntu/.config/nara/id.json          <-- GANTI INI sama path wallet lo
```

---

### **File 3: nara.sh (JANGAN EDIT!)**

Script ini udah bener. Kecuali lo mau:
- Ganti max_tokens/temperature (line 128-130)
- Ganti logika answer cleaning (line 62-101)
- **DONT TOUCH** line 120-133 (curl API call) - udah di-fix!

---

## ➕ CARA NAMBAH WALLET (Multi-Wallet)

Default cuma 1 wallet (W1). Kalo mau nambah W2, W3, W4:

### **Step 1: Edit config - Tambah wallet paths**

```bash
# CLI Path
CLI=/home/ubuntu/node_modules/.bin/naracli

# Log Path
LOG=/home/ubuntu/nara_multi.log

# TAMBAH WALLET BARU DI SINI:
W1=/home/ubuntu/.config/nara/id.json
W2=/home/ubuntu/.config/nara/id2.json    # <-- TAMBAH
W3=/home/ubuntu/.config/nara/id3.json    # <-- TAMBAH (optional)
W4=/home/ubuntu/.config/nara/id4.json    # <-- TAMBAH (optional)
```

### **Step 2: Edit nara.sh - Loop semua wallet**

**Cari fungsi `submit_and_log()` (line 144-165), ganti jadi:**

```bash
submit_and_log() {
    local answer="$1"
    
    # LOOP SEMUA WALLET
    for WALLET in "$W1" "$W2" "$W3" "$W4"; do
        [ -z "$WALLET" ] && continue  # Skip kalo kosong
        
        RES=$($CLI --wallet "$WALLET" quest answer "$answer" 2>&1)
        
        if echo "$RES" | grep -qi "correct"; then
            STATUS="✓ CORRECT"
        elif echo "$RES" | grep -qi "wrong"; then
            STATUS="✗ WRONG"
        else
            STATUS="? UNKNOWN"
        fi
        
        ALL_NUMS=$(echo "$RES" | grep -oE '[0-9]+(\.[0-9]+)?')
        SLOT_POS=$(echo "$ALL_NUMS" | sed -n '1p')
        REWARD_AMT=$(echo "$ALL_NUMS" | sed -n '2p')
        
        [ -z "$SLOT_POS" ] && SLOT_POS="-"
        [ -z "$REWARD_AMT" ] && REWARD_AMT="-"
        
        log "WALLET:$(basename "$WALLET") | $STATUS | SLOT: $SLOT_POS | REWARD: $REWARD_AMT"
    done
}
```

**Intinya:**
1. Tambah W2, W3, W4 di `config`
2. Ganti `$W1` jadi `for WALLET in "$W1" "$W2" ...` di `submit_and_log()`

---

## ✅ CHECKLIST SEBELUM RUN

Pastiin semua ini udah bener:

```bash
# 1. Cek .env ke-load gak:
cd /home/ubuntu/mining-nara  # <-- GANTI ini sama folder lo
source .env
echo $FWK   # Harus keluar API key lo (bukan kosong!)

# 2. Cek config ke-load gak:
source config
echo $CLI   # Harus keluar path naracli
echo $W1    # Harus keluar path wallet

# 3. Cek wallet file exist:
ls -la $W1  # Harus keluar "id.json" atau wallet file lo

# 4. Cek naracli bisa jalan:
naracli --version  # Atau: $CLI --version

# 5. Cek wallet valid:
naracli --wallet $W1 wallet balance  # Atau: $CLI --wallet $W1 wallet balance
```

**Kalo ada yang error**, balik ke section "Apa Yang Harus Diubah" di atas.

## Cara Run

**⚠️ PENTING:** Ganti `/home/ubuntu/mining-nara` sama folder tempat lo simpen script ini!

### Start Mining

```bash
# Ganti ini sama folder lo!
cd /home/ubuntu/mining-nara
./nara.sh
```

Atau background mode:
```bash
nohup ./nara.sh > /dev/null 2>&1 &
```

### Stop Mining

```bash
# Cari PID nara.sh:
ps aux | grep nara.sh

# Kill process:
kill <PID>
```

### Cek Log Realtime

```bash
tail -f /home/ubuntu/nara_pro.log
```

### Cek Status Wallet

```bash
# Cek credits & slots:
naracli --wallet ~/.config/nara/id.json quest status

# Cek balance:
naracli --wallet ~/.config/nara/id.json wallet balance
```

## Troubleshooting

### Error: "FWK not set"
```
ERROR: FWK (API key) not set. Define in .env file
```
**Fix:**
- Cek file `.env` ada gak di **folder yang sama** dengan `nara.sh`
- Cek isi `FWK=` (jangan ada spasi setelah =)
- Cek lo run dari folder yang bener: `cd /path/ke/folder/nara-mining`

### Error: "W1 not set"
```
ERROR: W1 not set. Define in config file
```
**Fix:**
- Cek file `config` ada gak di folder yang sama dengan `nara.sh`
- Cek path wallet di `W1=` bener gak (coba `ls -la /path/wallet`)
- Cek lo run dari folder yang bener: `cd /path/ke/folder/nara-mining`

### Error: "CLI not set"
```
ERROR: CLI not set. Define in config file
```
**Fix:**
- Cek file `config` ada gak di folder yang sama dengan `nara.sh`
- Install naracli dulu: `npm install -g naracli`
- Atau sesuaiin path di config: `CLI=/path/ke/naracli` (cek pake `which naracli`)

### Error curl authorization failed
API key salah atau expired.
**Fix:** Update `FWK` di `.env` dengan key baru dari Fireworks.

## Format Output Log

```
02:15:32 | === START SPEED MODE BOT (1 WALLET) ===
02:15:33 | ==============================
02:15:33 | ROUND: 1234
02:15:33 | SLOTS: 5 | CREDIT: 10
02:15:33 | QUESTION: What is 2+2?
02:15:33 | AI RAW: 4
02:15:33 | FINAL ANSWER: 4
02:15:33 | AI TIME: 850ms
02:15:34 | WALLET:id.json | ? CORRECT | SLOT: 2 | REWARD: 1.25
```

**Status:**
- `? CORRECT` = Jawab bener, dapet reward
- `? WRONG` = Jawab salah
- `? UNKNOWN` = Status gak jelas (cek manual)

## Tips

1. **Jangan share file `.env`** - isinya API key rahasia
2. **Backup wallet** - file `id.json` adalah private key, backup ke tempat aman
3. **Monitor log** - sering cek `tail -f nara_pro.log`
4. **Twitter bind** - binding Twitter dapet 20 NARA + 100 credits
5. **Ganti model** - kalo Fireworks error, ganti model di `.env`

## Command Cheat Sheet

```bash
# Start (ganti path sesuai folder lo)
cd /home/ubuntu/mining-nara && ./nara.sh

# Background start (jalan di belakang)
nohup /home/ubuntu/mining-nara/nara.sh > /dev/null 2>&1 &

# Cek log (ganti path sesuai LOG di config lo)
tail -100f /home/ubuntu/nara_pro.log

# Cek running process
ps aux | grep nara

# Stop
kill $(pgrep -f nara.sh)

# Cek wallet status (ganti path wallet lo)
naracli --wallet /home/ubuntu/.config/nara/id.json wallet status

# Cek quest status (ganti path wallet lo)
naracli --wallet /home/ubuntu/.config/nara/id.json quest status
```

## Butuh Bantuan?

- Cek log: `tail -f nara_pro.log`
- Cek error message terakhir
- Pastiin `.env` & `config` ke-load bener
- Validasi wallet path pake `ls -la` (make sure file exists)
