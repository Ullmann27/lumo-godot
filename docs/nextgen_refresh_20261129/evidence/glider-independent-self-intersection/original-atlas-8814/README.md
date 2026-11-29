# Independent original-atlas Glider 8814 check

The exact candidate SHA256 is `b050b38fbee5f30ac790a14d136fc780012ddeaefeb309202e2024c6fb412f64` (517036 bytes, 8814 triangles). This is a separate measured prototype, not an accepted 3000-triangle asset.

The original common probe is Git blob `62571e5c7007ee5fc72b1c359f5a27355a641ba0`. Its wrapper asserts that identity and replaces only the candidate input and output basenames. The same 578 ray locations produce 569 eligible original thin-wall pairs. There are zero new backface-first hits, zero missing candidate pairs and zero positive gaps below half the original. Minimum signed gap ratio is 0.6076288311613083.

Using the same 512 deterministic area-weighted samples per direction, the largest sampled candidate-to-original point-to-triangle distance is 0.0019094988791195178, and original-to-candidate is 0.002928130911430286. These are original GLB units and sampled lower bounds on the continuous maximum, not a Hausdorff certificate. The source extent is 0.9521490037441254. A finite local regression test does not establish global collision safety or performance.

The complete ray records are included and their canonical hash was checked against the report. No source, product, material, test threshold, branch ref or triangle budget was changed by this independent check. The original material/atlas preservation claim belongs to the source-bound generator report and remains subject to renderer/runtime/PCK acceptance; this evidence records the actual independent geometry/ray measurements.
