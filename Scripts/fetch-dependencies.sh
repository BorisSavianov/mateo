#!/bin/zsh
# Fetches the large files Mateo needs at fixed versions and refuses any that were altered.
# They go into Vendor/, which is not committed. Run it again any time: what is there is checked, not fetched.
#
# Now: Stockfish 19 (GPL v3) and its network. The app builds its source and includes the network;
# the tests also use it, built as a program, as a second opinion on the rules. Run this once before building.
# Then Maia-3's weights (AGPL v3), the opponent. Scripts/maia/convert.py turns them into the model the app uses.
# With --scanning also the model for scanning a board, only for its tests. Its licence (PolyForm Noncommercial 1.0.0)
# forbids commercial use, so it is never part of the app or of this repository. The app fetches its own when you agree.
set -euo pipefail

vendor=${0:A:h:h}/Vendor
downloads=$vendor/downloads
network=nn-1a298aa575a0.nnue
mkdir -p $downloads $vendor/build

fetch() { # url sha256 name
  local file=$downloads/$3
  if [[ ! -f $file ]]; then
    print "Downloading $3"
    curl --fail --silent --show-error --location --proto '=https' --output $file.part $1
    mv $file.part $file
  fi
  if [[ $(shasum -a 256 $file | cut -d' ' -f1) != $2 ]]; then
    print -u2 "$file does not match its recorded SHA-256. Delete that file and run this again."
    exit 1
  fi
}

fetch https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_19.tar.gz \
  519b653d0d1ffb96531d982ccbe5c6a19425e8388e0e3c2f70f34b424ab32d76 stockfish-19.tar.gz
fetch https://tests.stockfishchess.org/api/nn/$network \
  1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2 $network
fetch https://huggingface.co/UofTCSSLab/Maia3-23M/resolve/51a0145a8178046f7de23119160b136672deeb2b/maia3-23m.pt \
  bce6cd1af5f0399ac7eed33fabb7a6a2ef6193662c2740f262bf93af7bfb3569 maia3-23m.pt
if [[ ${1:-} == --scanning ]]; then
  fetch https://huggingface.co/joelseytre/chessq-lite/resolve/b1d9bbe8ec5b095c50abf0c10de1b39e40692b45/cq-nano-384-v6-coreml-fp16-r1.mlpackage.zip \
    7bd7f82aa8d62eecec9b37d2f45005f6ed17893ee5b9420836dca714ae4213dd cq-nano-384-v6-coreml-fp16-r1.mlpackage.zip
fi

# GRDB 7.12.1 (MIT), the database library. Its folders are compared by the hashes Git gives them.
grdb=$vendor/GRDB.swift
if [[ ! -d $grdb ]]; then
  print "Downloading GRDB 7.12.1"
  git clone --quiet --depth 1 --branch v7.12.1 https://github.com/groue/GRDB.swift $grdb
fi
check=$(mktemp -d)
git -C $check init --quiet
for part in GRDB Sources Package.swift; do cp -R $grdb/$part $check/; done
git -C $check add --all --force
if [[ $(git -C $check write-tree) != 57e05445d57631793686fd1552b2cf003c1f7be6 ]]; then
  print -u2 "$grdb does not match GRDB 7.12.1. Delete that folder and run this again."
  exit 1
fi
rm -rf $check

src=$vendor/build/Stockfish-sf_19/src
# The package compiles this source (Modules/Sources/CStockfish/stockfish points here).
[[ -d $src ]] || tar -xzf $downloads/stockfish-19.tar.gz -C $vendor/build
if [[ ! -x $vendor/stockfish ]]; then
  ln -sf $downloads/$network $src/$network
  print "Building Stockfish 19"
  if ! make -C $src -j$(sysctl -n hw.ncpu) build ARCH=apple-silicon > $vendor/build/stockfish.log 2>&1; then
    print -u2 "The build failed; see $vendor/build/stockfish.log"
    exit 1
  fi
  mv $src/stockfish $vendor/stockfish
  make -C $src objclean > /dev/null 2>&1
fi
print "Ready: $vendor/stockfish"
[[ -d $vendor/maia/Maia3.mlpackage ]] || print "Still needed: the opponent. See Scripts/maia/convert.py."
