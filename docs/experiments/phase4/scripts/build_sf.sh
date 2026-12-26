#!/bin/zsh
# usage: build_sf.sh <src> <sdk> <target triple> <outdir>
setopt extendedglob
S=$1; SDK=$(xcrun --sdk $2 --show-sdk-path); TGT=$3; OUT=$4; mkdir -p $OUT
CXX=$(xcrun --sdk $2 --find clang++)
FLAGS=(-std=c++17 -O3 -funroll-loops -DNDEBUG -DIS_64BIT -DUSE_POPCNT -DUSE_NEON=8 -DUSE_NEON_DOTPROD -march=armv8.2-a+dotprod -DNNUE_EMBEDDING_OFF -fno-exceptions -isysroot $SDK -target $TGT -I$S)
fail=0
for f in $S/*.cpp $S/nnue/*.cpp $S/nnue/features/*.cpp $S/syzygy/*.cpp; do
  b=${f:t:r}; [[ $b == main ]] && continue
  while (( ${#jobstates} >= 8 )); do sleep 0.05; done
  $CXX $FLAGS -c $f -o $OUT/$b.o 2>> $OUT/errors.txt &
done
wait
xcrun --sdk $2 ar rcs $OUT/libstockfish.a $OUT/*.o
echo "objects: $(ls $OUT/*.o | wc -l) library: $(stat -f %z $OUT/libstockfish.a) bytes, errors: $(grep -c 'error:' $OUT/errors.txt)"
grep -m5 -E 'error:|warning:' $OUT/errors.txt
true
