# Panel testowy (strona artifactu)

`index.html` – strona z grą (Godot Web) i panelem testowym: seed, kolor jelit, animacje, stany, sterowanie dotykowe.
`gallery.html` – galeria: mapy seedów, atlas, nagrania.

Pliki silnika nie są w repo. Zbuduj je: `godot --headless --path . --export-release Web build/web/index.html`.
Na hosta trafiają jako `engine.js` (wasm gzip + base64, `window.__WASMGZ`) i `pck.js` (`window.__PCK`), bo host nie serwuje `.pck`/`.gz`, a `.wasm` ma limit 32 MiB.
