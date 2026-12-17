#!/bin/sh
# Checks, byte for byte, that the source published on the network is the same
# one that lives here.
#
# On Gno.land the source lives on chain, so this is not comparing a binary hash
# against an artifact: it downloads the code the node executes and compares it
# with the repository. Nobody reading the README has to take anyone's word for
# which version is running.
#
# Two differences are legitimate and handled here; no other one is accepted:
#
# 1. the "module" line of gnomod.toml carries the deploy path, which only
#    exists once an address is chosen. The comparison is against the
#    gnomod.toml generated for that path, not the one in the repository;
# 2. the chain appends an [addpkg] section to gnomod.toml with who published,
#    in which block, and with what deposit ceiling. That did not come from here,
#    it came from the node. The script separates that section, compares only
#    what is ours, and prints the section, which is itself the proof of who
#    published.
#
# Trailing newlines are trimmed on both sides: the query returns the content
# inside a text envelope and does not preserve the end of the file exactly.
# Everything else is compared byte for byte.
#
# Run:
#   docker run --rm -v <project>:/work -e CHAVE=selo-dev2 gno-dev:local sh /work/scripts/diff-fonte.sh
set -u
. /work/scripts/lib-rede.sh

REALM="${REALM:-selo}"
LOG="$OUT/diff-fonte-$REALM-$REDE.log"
open_key "$CHAVE" >/dev/null 2>&1
PKG="$(realm_path)" || exit 1
DIR="$(stage_source "$PKG" "$REALM")"
diffs=0

# trim <file> -> content without trailing blank lines, with one final newline
trim() {
  sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}' "$1" | sed -e '$a\'
}

{
  echo "# Published source against repository source"
  echo "network: $REDE ($CHAINID)"
  echo "realm:   $PKG"
  echo "local:   /work/realm/$REALM"
  echo

  LIST="$(gnokey query vm/qfile --data "$PKG" --remote "$RPC" 2>&1 | data_only)"
  if [ -z "$LIST" ]; then
    echo "STOPPED: the network did not return the realm's file list."
    exit 1
  fi
  echo "published files: $(echo "$LIST" | tr '\n' ' ')"
  echo

  for f in $LIST; do
    local_file="$DIR/$f"
    downloaded="/tmp/published-$f"
    gnokey query vm/qfile --data "$PKG/$f" --remote "$RPC" 2>&1 | data_only > "$downloaded"

    if [ ! -f "$local_file" ]; then
      echo "$f: PUBLISHED BUT MISSING HERE"
      diffs=$((diffs + 1))
      continue
    fi

    # The [addpkg] section is the node's stamp, not our code: it leaves the
    # comparison and is printed in full, because it says who published and when.
    stamp=""
    if grep -q '^\[addpkg\]' "$downloaded"; then
      stamp="$(sed -n '/^\[addpkg\]/,$p' "$downloaded")"
      sed -i '/^\[addpkg\]/,$d' "$downloaded"
    fi

    trim "$local_file"  > /tmp/local-normalised
    trim "$downloaded"  > /tmp/chain-normalised

    if cmp -s /tmp/local-normalised /tmp/chain-normalised; then
      echo "$f: identical ($(wc -c < /tmp/local-normalised) bytes, sha256 $(sha256sum < /tmp/local-normalised | cut -c1-16)...)"
    else
      echo "$f: DIFFERENT"
      diff /tmp/local-normalised /tmp/chain-normalised | head -20
      diffs=$((diffs + 1))
    fi
    if [ -n "$stamp" ]; then
      echo "$f: node stamp, added by the chain and not by us:"
      printf '%s\n' "$stamp" | sed 's/^/    /'
    fi
  done

  # A file that exists here and was not published is a difference too.
  for local_file in "$DIR"/*; do
    name="$(basename "$local_file")"
    echo "$LIST" | grep -qx "$name" || {
      echo "$name: EXISTS HERE BUT WAS NOT PUBLISHED"
      diffs=$((diffs + 1))
    }
  done

  echo
  if [ "$diffs" -eq 0 ]; then
    echo "VERIFIED: the code the network runs is exactly this repository."
  else
    echo "FAILED: $diffs file(s) differ between the network and the repository."
  fi
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
grep -q '^VERIFIED' "$LOG"
