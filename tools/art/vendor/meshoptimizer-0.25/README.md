# Pinned meshoptimizer source for offline fleet assets

Upstream: <https://github.com/zeux/meshoptimizer>, tag `v0.25`, commit
`6daea4695c48338363b08022d2fb15deaef6ac09`. `LICENSE.md` is the byte-identical
upstream MIT license, including its copyright notice. `PROVENANCE.json` records
the exact upstream blobs and SHA-256 hashes. `simplifier.upstream.cpp` retains the
unaltered baseline; `simplifier.cpp` contains the explicitly described local
UV and topology guards. Their complete patch can be inspected with
`diff -u simplifier.upstream.cpp simplifier.cpp`.

The production generator compiles these local sources with
`g++ -std=c++11 -O2 -fPIC -shared simplifier.cpp allocator.cpp -o libmeshopt.so`.
It never downloads source, loads a cloud service or changes the originals. The
recorded build uses GCC 14.2.0, Python 3.12 and NumPy 2.3.5. The resulting shared
library exists only in the temporary build directory. Neither this library nor
Python/NumPy is a game runtime dependency.

The generator and independent validator require the complete 28-file family,
the pinned source manifest, fixed 14,000/12,500 triangle caps, strict decreasing
triangle and vertex counts, exact original POSITION+UV corners, preserved
topological boundary/known-defect sets, chart coverage and bounded final normals.
The measured QEM number is not a Hausdorff distance or a thin-wall guarantee.
Rendered fleet comparisons and the separate spatial regression evidence remain
required. See `docs/nextgen_refresh_20261129/FLEET_LOD_EXPORT_VALIDATION.md`.
