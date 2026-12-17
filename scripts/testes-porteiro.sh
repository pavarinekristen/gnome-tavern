#!/bin/sh
# Runs the directory's tests. It imports the seal registry at the path the
# registry is actually deployed to, so the registry source has to be staged
# under that same path before the test machine will resolve the import.
#
# Run: docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/testes-porteiro.sh
set -eu
OUT="${OUT:-/work/docs/evidencias}"
SELO_PATH="${SELO_PATH:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo}"
PORTEIRO_PATH="${PORTEIRO_PATH:-gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v2}"
mkdir -p "$OUT"

montar() {
  destino="/gno/examples/$2"
  rm -rf "$destino" && mkdir -p "$destino"
  cp /work/realm/$1/*.gno "$destino/"
  sed "s|^module = .*|module = \"$2\"|" "/work/realm/$1/gnomod.toml" > "$destino/gnomod.toml"
}

montar selo "$SELO_PATH"
montar porteiro "$PORTEIRO_PATH"

cd "/gno/examples/$PORTEIRO_PATH"
gno test -v . 2>&1 | tee "$OUT/testes-porteiro.log"
echo "evidence: $OUT/testes-porteiro.log"
