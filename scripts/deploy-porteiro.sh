#!/bin/sh
# Publishes the directory realm. It is a separate script from deploy.sh because
# the directory imports the registry at the registry's deployed path, which has
# to be written into the source before it is uploaded.
#
# Run: docker run --rm -v <project>:/work -e CHAVE=<key> gno-dev:local sh /work/scripts/deploy-porteiro.sh
set -u
. /work/scripts/lib-rede.sh

GAS_WANTED="${GAS_WANTED_DEPLOY:-35000000}"
GAS_FEE="${GAS_FEE_DEPLOY:-40000ugnot}"
SELO_PATH="${SELO_PATH:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo}"

LOG="$OUT/deploy-porteiro-$REDE.log"
HASHFILE="$OUT/deploy-porteiro-$REDE.hash"

open_key "$CHAVE" || exit 1
ADDR="$(address "$CHAVE")"
# A published path on Gno.land is immutable, so a change to the source cannot go
# back to the path it came from: it goes to a new one. PKGPATH is how a new
# version picks that path; the default is the first one this key published.
PKG="${PKGPATH:-gno.land/r/$ADDR/porteiro}"

preparar() {
  rm -rf /tmp/porteiro && mkdir -p /tmp/porteiro
  # Only the realm source goes up, never the tests.
  cp /work/realm/porteiro/porteiro.gno /tmp/porteiro/
  sed "s|^module = .*|module = \"$PKG\"|" /work/realm/porteiro/gnomod.toml > /tmp/porteiro/gnomod.toml
  printf '/tmp/porteiro'
}

{
  echo "# Deploy of the directory"
  echo "network:  $REDE ($CHAINID)"
  echo "key:      $CHAVE"
  echo "address:  $ADDR"
  echo "pkgpath:  $PKG"
  echo "reads:    $SELO_PATH"
  echo

  if is_published "$PKG" || gnokey query vm/qfile --data "$PKG" --remote "$RPC" 2>&1 | grep -q 'porteiro.gno'; then
    echo "## already published"
    [ -f "$HASHFILE" ] && echo "transaction: $(cat "$HASHFILE")"
  else
    DIR="$(preparar)"
    echo "## dry run"
    DRY="$(tx "$CHAVE" addpkg -pkgpath "$PKG" -pkgdir "$DIR" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate only -chainid "$CHAINID" -remote "$RPC")"
    echo "$DRY" | grep -Ev '^Enter password\.$|^$'
    case "$DRY" in *OK!*) : ;; *) echo "## STOPPED: the dry run failed."; exit 1 ;; esac

    echo
    echo "## publishing"
    REAL="$(tx "$CHAVE" addpkg -pkgpath "$PKG" -pkgdir "$DIR" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate skip -chainid "$CHAINID" -remote "$RPC")"
    echo "$REAL" | grep -Ev '^Enter password\.$|^$'
    HASH="$(tx_hash "$REAL")"
    [ -n "$HASH" ] && printf '%s\n' "$HASH" > "$HASHFILE"
    wait_block
  fi

  echo
  echo "## the page"
  gnokey query vm/qrender --data "$PKG:" --remote "$RPC" 2>&1 | data_only | head -12
  echo
  [ -f "$HASHFILE" ] && echo "transaction: $(explorer "$(cat "$HASHFILE")")"
  echo "page:        $(page "$PKG")"
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
