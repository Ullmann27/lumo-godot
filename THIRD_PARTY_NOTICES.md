# Third-Party Notices

## GDQuest godot-shaders – directional tint technique

Lumo Kart's `assets/shaders/kart_stylized_vertex_tint.gdshader` is an original adaptation of the directional-tint technique demonstrated in GDQuest's open-source shader collection.

Source: https://github.com/gdquest-demos/godot-shaders

MIT License

Copyright (c) 2020 GDQuest

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Research-only references

TheDuckCow/godot-road-generator (MIT) and TokisanGames/Terrain3D (MIT) were reviewed as architecture/authoring references. Their plugins are not vendored by this branch.

## LUMO Kart motor recordings and driving music (29 November 2026)

The new motor voices in `assets/audio/kart/motors/` combine CC0 recordings and
CC0 synthetic layers published by Ziph, GiocoSound, AndrewAlexander, soundjoao,
overmedium, lmbubec, Sclolex, Tim_Verberne, microman502 and greatsoundstube.
These are 24 individually designed sound profiles, not recordings of 24 separate
cars. Freesound inputs use the publicly provided HQ MP3 versions. Exact source
pages, download URLs, authors, source hashes, selected segments and processing
are documented in that directory's `CREDITS.md` and `manifest.json`.

The five complete music loops in `assets/audio/kart/music_refresh/` are by
MintoDog, published under CC0 on OpenGameArt:

- Sunny City: https://opengameart.org/content/sunny-city
- Cool Highway [Remake]: https://opengameart.org/content/cool-highway-remake
- Joyful Jungle: https://opengameart.org/content/joyful-jungle
- Hot Roadway [Remake]: https://opengameart.org/content/hot-roadway-remake
- Pure Raceway: https://opengameart.org/content/pure-raceway

Music processing retains the complete original arrangements and tempos, with
linear loudness matching and Ogg Vorbis encoding. Exact input and output hashes
and measurements are in `assets/audio/kart/music_refresh/manifest.json`.

CC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/
The original files are identified by their authors' release pages; the project
claims no authorship of their recordings or compositions.

## meshoptimizer 0.25 – offline fleet geometry preparation

The fleet geometry generator vendors meshoptimizer 0.25 from upstream commit
`6daea4695c48338363b08022d2fb15deaef6ac09` in
`tools/art/vendor/meshoptimizer-0.25/`. Local modifications constrain topology,
UV orientation and original texture-chart coverage during simplification.
This is an offline authoring dependency; the Android application loads the
prepared meshes without invoking the simplifier or a remote service.

Upstream source: https://github.com/zeux/meshoptimizer/tree/6daea4695c48338363b08022d2fb15deaef6ac09

The original license is also retained unchanged at
`tools/art/vendor/meshoptimizer-0.25/LICENSE.md`:

MIT License

Copyright (c) 2016-2025 Arseny Kapoulkine

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

