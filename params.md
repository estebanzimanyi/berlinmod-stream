# Corpus-derived streaming query parameters

The BerlinMOD streaming benchmark parameters are **derived from the corpus
itself** — not hardcoded — so every platform (Flink, Kafka, Nebula) runs the
identical query parameters by construction, and the values stay selective on any
scale factor. The derivation is implemented once in
[`BerlinMODCorpus.derive()`](java/berlinmod/BerlinMODCorpus.java); this file is
the language-agnostic spec.

Given a loaded corpus (instants reprojected to WGS84), compute the centroid
`(cLon, cLat)`, the lon/lat extent `(exLon, exLat)` = max − min, the sorted set
of vehicle ids, and the time span `span = maxT − minT`:

| Parameter | Derivation | Used by |
|-----------|-----------|---------|
| `pLon, pLat` | corpus centroid `(cLon, cLat)` | proximity queries (Q3) |
| `radiusMetres` | `5000` m | Q3 dWithin |
| `dMeetMetres` | `5000` m | pair-meeting (Q5) |
| bbox `xmin..ymax` | centroid ± `0.25 × extent` | region queries (Q4) |
| `pois[1..3]` | `(c, 2000 m)`, `(c + 0.1·ext, 1000 m)`, `(c − 0.1·ext, 2000 m)` | multi-POI (Q7) |
| `targetId` | median vehicle id | id-filter (Q2) |
| `xId, yId` | first / median vehicle id | pair queries |
| `windowSeconds` | `max(1, span / 1000 / 200)` → ≈200 windows | windowed form |
| `snapshotTickMillis` | `max(1000, windowSeconds·1000 / 2)` | snapshot form |

Because the derivation is a pure function of the canonical corpus, the parameters
are identical across all three stream platforms — there is no per-platform
parameter file to drift.
