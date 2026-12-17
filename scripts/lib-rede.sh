#!/bin/sh
# Shared helpers for every script that talks to a Gno.land network.
# Not meant to run on its own: the other scripts load it with
#   . /work/scripts/lib-rede.sh
#
# Environment variables:
#   REDE    onyx (default) or main
#   CHAVE   key name in the container keybase (default selo-dev2)
#   CHAVE2  second key, used where a script needs two different signers
#   SENHA   password encrypting the keys on disk, overriding the files below
#   PKGPATH realm path, when it should not be derived from the key
#   OUT     evidence directory (default /work/docs/evidencias)
#
# Two files per key live in /work/.secrets/, which is kept out of git:
#   <name>.txt       the recovery phrase
#   <name>.password  the password that encrypts the key on disk
#
# Neither is ever printed to the screen or written to a log, and neither has a
# default in this file. A password hardcoded here would be a published password
# for a key that holds real funds.

REDE="${REDE:-onyx}"
case "$REDE" in
  onyx) CHAINID="${CHAINID:-onyx-1}"; RPC="${RPC:-https://rpc.onyx.testnets.gno.land:443}" ;;
  main) CHAINID="${CHAINID:-gnoland-1}"; RPC="${RPC:-https://rpc.gno.land:443}" ;;
  *) echo "unknown REDE: $REDE (use onyx or main)" >&2; exit 1 ;;
esac

CHAVE="${CHAVE:-selo-dev2}"
OUT="${OUT:-/work/docs/evidencias}"

# key_password <name> -> the password that encrypts that key on disk.
# SENHA wins if it is set, so a one-off run can pass it in; otherwise it comes
# from the per-key file. There is deliberately no fallback value: a script that
# cannot find the password stops instead of trying a guess.
key_password() {
  if [ -n "${SENHA:-}" ]; then
    printf '%s' "$SENHA"
    return 0
  fi
  f="/work/.secrets/${1:?give the key name}.password"
  if [ ! -f "$f" ]; then
    echo "no password for key $1: set SENHA or create $f" >&2
    return 1
  fi
  tr -d '\r\n' < "$f"
}

# The fee is charged in full, not by gas consumed: measured on Onyx, an addpkg
# with -gas-fee 1000000ugnot spent all 1000000 while using 14843723 gas, which
# at 1ugnot/1000gas would be worth 14844. So -gas-wanted stays close to real
# usage and the fee only has to cover that ceiling, with little slack.
GAS_FEE="${GAS_FEE:-15000ugnot}"
GAS_WANTED="${GAS_WANTED:-10000000}"
MAX_DEPOSIT="${MAX_DEPOSIT:-20000000ugnot}"
mkdir -p "$OUT"

# open_key <name> [phrase file]
# Imports the key into the container's ephemeral keybase if it is not there yet.
# The phrase goes in through stdin and never reaches any output.
open_key() {
  name="${1:?give the key name}"
  phrase_file="${2:-/work/.secrets/$name.txt}"
  if gnokey list 2>/dev/null | grep -q "[[:space:]]$name[[:space:]]"; then
    return 0
  fi
  if [ ! -f "$phrase_file" ]; then
    echo "missing recovery phrase at $phrase_file" >&2
    return 1
  fi
  pw="$(key_password "$name")" || return 1
  { bip39_phrase "$phrase_file"; printf '%s\n%s\n' "$pw" "$pw"; } \
    | gnokey add -recover -insecure-password-stdin -nobackup -quiet "$name" >/dev/null 2>&1 \
    || { echo "could not import key $name" >&2; return 1; }
}

# bip39_phrase <file> -> prints only the line that is a recovery phrase.
# The file has notes around it, so the line is picked by shape: 12, 15, 18, 21
# or 24 words, all lowercase letters. The output goes straight into gnokey's
# stdin and never to the screen or to a log.
bip39_phrase() {
  awk '
    { ok = (NF == 12 || NF == 15 || NF == 18 || NF == 21 || NF == 24)
      for (i = 1; i <= NF && ok; i++) if ($i !~ /^[a-z]+$/) ok = 0
      if (ok) { print; exit } }
  ' "${1:?give the file}"
}

# create_key <name>
# Creates a new key. The recovery phrase is written to /work/.secrets/, which is
# outside git, and never passes through the screen: gnokey's whole output goes
# straight into the file. If the file already exists the key is imported back
# instead of a different one being created, so the address never changes by
# itself.
create_key() {
  name="${1:?give the key name}"
  if gnokey list 2>/dev/null | grep -q "[[:space:]]$name[[:space:]]"; then
    return 0
  fi
  mkdir -p /work/.secrets
  if [ -f "/work/.secrets/$name.txt" ]; then
    open_key "$name"
    return $?
  fi
  # A key with no password file of its own gets a fresh random one, written
  # beside its phrase. Nothing is invented at signing time.
  if [ -z "${SENHA:-}" ] && [ ! -f "/work/.secrets/$name.password" ]; then
    head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n' > "/work/.secrets/$name.password"
    chmod 600 "/work/.secrets/$name.password" 2>/dev/null
  fi
  pw="$(key_password "$name")" || return 1
  printf '%s\n%s\n' "$pw" "$pw" \
    | gnokey add -insecure-password-stdin "$name" > "/work/.secrets/$name.txt" 2>&1
  chmod 600 "/work/.secrets/$name.txt" 2>/dev/null
  if ! gnokey list 2>/dev/null | grep -q "[[:space:]]$name[[:space:]]"; then
    echo "could not create key $name" >&2
    return 1
  fi
}

# address <name> -> prints the key's g1... address
address() {
  gnokey list 2>/dev/null \
    | grep "[[:space:]]${1:?give the key name}[[:space:]]" \
    | sed -n 's/.*addr: \(g1[0-9a-z]*\).*/\1/p' | head -1
}

# balance <address> -> prints the raw balance (for example 50000000ugnot)
balance() {
  gnokey query "bank/balances/${1:?give the address}" --remote "$RPC" 2>/dev/null \
    | sed -n 's/^data: "\(.*\)"$/\1/p' | head -1
}

# ugnot <balance> -> just the number of ugnot, or empty
ugnot() {
  printf '%s' "$1" | sed -n 's/ugnot.*//p' | tr -cd '0-9'
}

# storage_deposit <pkgpath> -> bytes and storage deposit charged to the realm
storage_deposit() {
  gnokey query vm/qstorage --data "${1:?give the pkgpath}" --remote "$RPC" 2>/dev/null \
    | sed -n 's/^data: //p' | head -1
}

# is_published <pkgpath> -> 0 if the realm is already on the network
is_published() {
  gnokey query vm/qfile --data "${1:?give the pkgpath}" --remote "$RPC" 2>&1 \
    | grep -q 'selo.gno'
}

# wait_block -> waits for the next block to close, because a query made in the
# same instant as the broadcast still sees the previous state
wait_block() {
  sleep "${ESPERA:-15}"
}

# tx_result <hash> -> asks the network what happened to the transaction.
# This is for the transactions that fail on purpose: they are broadcast with
# -simulate skip, so the CLI reports "accepted into a block" and it is the chain
# that refuses them. The reason only shows up here.
tx_result() {
  h="$(printf '%s' "${1:?give the hash}" | sed 's|%|%25|g; s|/|%2F|g; s|+|%2B|g; s|=|%3D|g')"
  json="$(curl -s "$RPC/tx?hash=%22$h%22" 2>/dev/null | tr -d '\n')"
  err="$(printf '%s' "$json" | sed -n 's/.*StringError.*"value": "\([^"]*\)".*/\1/p')"
  if [ -n "$err" ]; then
    echo "result:  refused by the chain, the transaction is in a block and failed"
    echo "message: $err"
    # The chain keeps even the source line that refused. Worth more than the message.
    # Matched with grep rather than sed, because a panic message can itself
    # contain escaped characters. The earlier sed pattern treated the first
    # backslash as the end of the field, so the attack whose message quoted a
    # path with <name> in it silently lost its source line, and a slide in the
    # demo video then claimed something the evidence did not show.
    # The leading \n is part of the match on purpose: without it the n of the
    # escaped newline gets taken for the first letter of the function name.
    printf '%s' "$json" \
      | grep -o '\\n[A-Za-z_][A-Za-z0-9_]* at gno\.land[^\\"]*\.gno:[0-9]*' \
      | head -1 | sed 's/^\\n//; s/^/where:   /'
  elif printf '%s' "$json" | grep -q 'success:true'; then
    echo "result:  accepted by the chain"
  else
    echo "result:  could not read the outcome from the network"
  fi
}

# data_only -> strips the "height:" header and the "data: " prefix off a query
data_only() {
  sed -n '2,$p' | sed 's/^data: //'
}

# realm_path -> gno.land/r/<key address>/selo
realm_path() {
  if [ -n "${PKGPATH:-}" ]; then
    printf '%s' "$PKGPATH"
    return 0
  fi
  addr="$(address "$CHAVE")"
  [ -n "$addr" ] || { echo "could not find the address of key $CHAVE" >&2; return 1; }
  printf 'gno.land/r/%s/selo' "$addr"
}

# stage_source <pkgpath> [realm dir] -> copies a realm to /tmp/<dir> ready to
# publish, and prints where it put it.
#
# Two things are rewritten on the way, and both are rewritten the same way here
# and in the deploy script, so that the source compared against the chain is the
# source that was uploaded:
#
#   module     has to declare the same path as the deploy, and that path is only
#              known at run time because it contains the publisher's address;
#   the import  of the registry, in the directory realm, points at wherever the
#              registry was published on this network.
stage_source() {
  target="${1:?give the pkgpath}"
  dir="${2:-selo}"
  destino="/tmp/$dir"
  rm -rf "$destino" && mkdir -p "$destino"
  # Only realm source, never tests.
  for f in /work/realm/"$dir"/*.gno; do
    case "$f" in *_test.gno) continue ;; esac
    cp "$f" "$destino/"
  done
  sed "s|^module = .*|module = \"$target\"|" /work/realm/"$dir"/gnomod.toml > "$destino/gnomod.toml"
  if [ -n "${SELO_PATH:-}" ]; then
    sed -i "s|gno.land/r/[a-z0-9]*/selo\"|$SELO_PATH\"|" "$destino"/*.gno
  fi
  printf '%s' "$destino"
}

# tx <key> <args...> -> runs gnokey maketx with that key's password on stdin
tx() {
  k="${1:?give the key}"; shift
  pw="$(key_password "$k")" || return 1
  printf '%s\n' "$pw" | gnokey maketx "$@" -insecure-password-stdin "$k" 2>&1
}

# tx_hash <output> -> pulls the transaction hash out, if there is one
tx_hash() {
  printf '%s' "$1" | sed -n 's/^TX HASH: *\(.*\)$/\1/p' | head -1
}

# explorer <hash> -> explorer link for the current network
explorer() {
  case "$REDE" in
    onyx) printf 'https://gnoscan.io/transactions/details?txhash=%s&chainId=onyx-1' "$1" ;;
    main) printf 'https://gnoscan.io/transactions/details?txhash=%s' "$1" ;;
  esac
}

# page <pkgpath> -> gnoweb link for the realm
page() {
  path="$(printf '%s' "$1" | sed 's|^gno.land||')"
  case "$REDE" in
    onyx) printf 'https://onyx.testnets.gno.land%s' "$path" ;;
    main) printf 'https://gno.land%s' "$path" ;;
  esac
}
