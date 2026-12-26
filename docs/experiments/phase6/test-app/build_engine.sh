#!/bin/zsh
# usage: build_engine.sh <bench folder> <stockfish src> <sdk> <target> <out>
B=$1; S=$2; SDK=$(xcrun --sdk $3 --show-sdk-path); OUT=$5; mkdir -p $OUT/o; CXX=$(xcrun --sdk $3 --find clang++)
F=(-std=c++17 -O3 -funroll-loops -DNDEBUG -DIS_64BIT -DUSE_POPCNT -DUSE_NEON=8 -DUSE_NEON_DOTPROD -march=armv8.2-a+dotprod -DNNUE_EMBEDDING_OFF -fno-exceptions -isysroot $SDK -target $4 -I$S)
for f in $S/*.cpp $S/nnue/*.cpp $S/nnue/features/*.cpp $S/syzygy/*.cpp $B/engine/engine.cpp; do
  b=${f:t:r}; [[ $b == main ]] && continue; [[ $f == $B/engine/engine.cpp ]] && b=bench_engine
  while (( ${#jobstates} >= 6 )); do sleep 0.05; done
  $CXX $F -iquote $B/engine -c $f -o $OUT/o/$b.o 2>> $OUT/errors.txt &
done; wait; xcrun --sdk $3 ar rcs $OUT/libbench.a $OUT/o/*.o 2>/dev/null; echo "$3: $(ls $OUT/o | wc -l | tr -d ' ') objects, $(grep -c 'error:' $OUT/errors.txt) errors"; grep -m8 'error:' $OUT/errors.txt; true
