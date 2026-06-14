#!/usr/bin/env bash
#
# Reproducibly build the MobilityFlink/MobilityKafka "union" JMEOS jar for a given
# ecosystem pin: JMEOS (functions.GeneratedFunctions) + the generated
# org.mobilitydb.meos.MeosOps* streaming facades.
#
# The facades are 1:1 forwarders generated from (a) the live JMEOS jar's method
# signatures and (b) the streaming-relevance baseline (which classifies each MEOS
# function into an object-model class + a streaming tier). They therefore always
# match the JMEOS surface of the pin you point this at — no manual fix-ups.
#
# Cross-stream JOIN operators (e.g. MeosSetSetJoin, the NxN tgeoarr join) are NOT
# emitted here: they are caller-written application logic and live as tracked
# source in the consuming repos. The baseline marks those functions 'cross-stream'.
#
# Usage:
#   build-union-jar.sh <jmeos-slim.jar> <jmeos-fat.jar> <meos-idl.json> <out-union.jar>
#
#   jmeos-slim.jar : JMEOS jar with functions.GeneratedFunctions (the artifact shipped
#                    into the repos; the facades are appended to a copy of it).
#   jmeos-fat.jar  : JMEOS fat jar (provides jnr.ffi on the compile classpath).
#   meos-idl.json  : the MEOS-API catalog for the same pin (object-model source).
#   out-union.jar  : path to write the assembled union jar.
#
# Requires: javap, javac, jar (JDK 21+), python3.
set -euo pipefail

[ $# -eq 4 ] || { sed -n '2,30p' "$0"; exit 2; }
JMEOS_SLIM=$(realpath "$1"); JMEOS_FAT=$(realpath "$2")
CATALOG=$(realpath "$3");    OUT=$4
HERE=$(cd "$(dirname "$(realpath "$0")")" && pwd)
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT

echo "[1/4] dump JMEOS-14l signatures from $JMEOS_SLIM"
javap -cp "$JMEOS_SLIM" functions.GeneratedFunctions > "$WORK/jmeos-sigs.txt"
echo "      $(grep -c 'public static' "$WORK/jmeos-sigs.txt") methods"

echo "[2/4] generate org.mobilitydb.meos.MeosOps* facades (object-model + free)"
export SIG_PATH="$WORK/jmeos-sigs.txt" CAT_PATH="$CATALOG" \
       BL_PATH="$HERE/baseline/streaming-relevance-baseline.json" \
       OUT_ROOT="$WORK/gen" OUT_PKG="org.mobilitydb.meos"
python3 "$HERE/gen_object_facades.py" >/dev/null
python3 "$HERE/gen_free_facades.py"   >/dev/null
echo "      $(ls "$WORK"/gen/src/main/java/org/mobilitydb/meos/MeosOps*.java | wc -l) facade classes"

echo "[3/4] compile facades against JMEOS (fat jar provides jnr)"
mkdir -p "$WORK/classes"
javac -proc:none -nowarn -cp "$JMEOS_FAT" -d "$WORK/classes" \
      "$WORK"/gen/src/main/java/org/mobilitydb/meos/*.java

echo "[4/4] assemble union jar = JMEOS + facades"
cp "$JMEOS_SLIM" "$OUT"
( cd "$WORK/classes" && jar uf "$(realpath "$OUT")" org/mobilitydb/meos/*.class )
echo "wrote $OUT"
echo "  functions.GeneratedFunctions : $(unzip -l "$OUT" | grep -c 'functions/GeneratedFunctions')"
echo "  MeosOps* facades             : $(unzip -l "$OUT" | grep -c 'MeosOps')"
