# streaming-codegen — the Flink/Kafka union JMEOS jar

MobilityFlink and MobilityKafka call MEOS through a **union JMEOS jar**:

```
functions.GeneratedFunctions          (JMEOS — the raw 1:1 MEOS FFI surface)
org.mobilitydb.meos.MeosOps*           (this module — streaming facades)
```

The `MeosOps*` facades are thin static forwarders, one Java class per MEOS
object-model class (`MeosOpsTFloat`, `MeosOpsTBox`, `MeosOpsSet`, …) plus
per-header "free function" facades (`MeosOpsFree*`) and a shared
`MeosOpsRuntime` (single `MEOS_AVAILABLE` probe). They exist so streaming
operators get a typed, tier-documented entry point instead of touching
`GeneratedFunctions` directly.

This module makes the union jar **reproducible from a pin** — no manual jar
surgery. The facades are generated from the *live* JMEOS jar's signatures, so
they always match the JMEOS surface of whatever pin you build against.

## Build it

```sh
streaming-codegen/build-union-jar.sh \
    <jmeos-slim.jar> <jmeos-fat.jar> <meos-idl.json> <out-union.jar>
```

- `jmeos-slim.jar` — the JMEOS jar shipped into the repos (`functions.GeneratedFunctions`).
- `jmeos-fat.jar`  — the JMEOS fat jar (provides `jnr.ffi` on the compile classpath).
- `meos-idl.json`  — the MEOS-API catalog for the **same** pin (object-model source).

It dumps the JMEOS signatures, generates the facades into `org.mobilitydb.meos`,
compiles them against JMEOS, and appends them to a copy of the slim jar. Drop the
result into `<repo>/.../jar/JMEOS.jar`.

### Pin-bump recipe (MEOS-API → JMEOS → here)

1. Regenerate the MEOS-API catalog from the pin (`run.py`), regenerate + build JMEOS
   from that catalog (`jar/JMEOS.jar`, `jar/JMEOS-fat.jar`).
2. `build-union-jar.sh <slim> <fat> <catalog> /tmp/union.jar`.
3. Copy `/tmp/union.jar` + the pin's `libmeos.so` into MobilityFlink/MobilityKafka,
   `mvn test` each.

## Inputs

- `gen_object_facades.py` / `gen_free_facades.py` — the generators (config via env:
  `SIG_PATH`, `CAT_PATH`, `BL_PATH`, `OUT_ROOT`, `OUT_PKG`; the driver sets them).
- `baseline/streaming-relevance-baseline.json` — classifies each MEOS function into an
  object-model class + a streaming tier (`stateless` / `bounded-state` / `windowed` /
  `cross-stream` / `io-meta` / `sequence-only`). Only the streamable tiers are emitted.

## What this does NOT generate

**Cross-stream join operators** (e.g. `MeosSetSetJoin`, the NxN `tgeoarr` set-set join)
are caller-written application logic — the baseline marks their functions `cross-stream`
("caller wraps in a join"). They live as **tracked source in the consuming repos**
(`org/mobilitydb/meos/MeosSetSetJoin.java`), not in this jar. The union jar is pure
bindings (JMEOS + facades).
