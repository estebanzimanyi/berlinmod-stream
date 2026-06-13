# berlinmod-streaming

Canonical shared assets for the **BerlinMOD streaming benchmark** — the single
source of truth consumed by [MobilityFlink](https://github.com/MobilityDB/MobilityFlink),
[MobilityKafka](https://github.com/MobilityDB/MobilityKafka), and
MobilityNebula via git submodule, mirroring how the three DB tools consume
[`berlinmod-portability`](https://github.com/estebanzimanyi/berlinmod-portability).

The platform repositories keep **only** their engine-specific query operators
(`Q*Function` / `Q*Processor`); the corpus loader, the corpus-derived query
parameters, and the bundled sample live here so they never diverge.

```
java/berlinmod/
  BerlinMODCorpus.java   # corpus loader + parameter derivation (platform-agnostic;
                         #   reads berlinmod_instants.csv, reprojects 3857→4326 via
                         #   MEOS geo_transform; the consumer initializes MEOS first)
  BerlinMODTrip.java     # the (vehicleId, timestampMs, lon, lat) event POJO
  PointOfInterest.java   # POI record (id, lon, lat, radiusMetres)
corpus/
  berlinmod_sample.csv   # the ONE bundled sample (vehicleId,timestampMs,lon,lat)
params.md                # the corpus-derived parameter spec (language-agnostic)
```

## Corpus

- **Sample** (`corpus/berlinmod_sample.csv`): a small pre-reprojected slice for
  local drivers and tests — no MEOS or generator needed.
- **Full corpus**: `berlinmod_instants.csv` produced by the BerlinMOD generator
  ([MobilityDB-BerlinMOD](https://github.com/MobilityDB/MobilityDB-BerlinMOD)),
  the instant-level export. `BerlinMODCorpus.fromInstantsCsv()` loads it and
  reprojects 3857→4326 through MEOS at load — the loader holds no projection
  mathematics of its own.

The catalog (cross-platform throughput timings + charts) lives in the canonical
benchmark repo at `MobilityDB-BerlinMOD/BerlinMOD/benchmarks/stream/`.

## Consuming it

Add as a submodule and put `java/berlinmod` on the build's source path; the
package is `berlinmod` (shared across consumers). Initialize MEOS on the loading
thread before calling `BerlinMODCorpus.fromInstantsCsv()`.
