#!/bin/zsh
# usage: build_grdb.sh <grdb> <sdk> <target> <out>
G=$1; SDK=$(xcrun --sdk $2 --show-sdk-path); OUT=$4; mkdir -p $OUT
xcrun --sdk $2 swiftc -O -wmo -parse-as-library -emit-library -static -emit-module -module-name GRDB -swift-version 6 -target $3 -sdk $SDK -D SQLITE_ENABLE_FTS5 -D SQLITE_ENABLE_SNAPSHOT -I $G/Sources/GRDBSQLite -emit-module-path $OUT/GRDB.swiftmodule -o $OUT/libGRDB.a $(find $G/GRDB -name "*.swift") 2> $OUT/grdb-errors.txt; echo "$2: exit $?, $(grep -c 'error:' $OUT/grdb-errors.txt) errors, $(ls -la $OUT/libGRDB.a | awk '{print $5}') bytes"; grep -m5 'error:' $OUT/grdb-errors.txt; true
