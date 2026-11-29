#!/usr/bin/env python3
"""Skleja src/ w jeden plik HTML.

train-to-hell.html          - do grania lokalnie (z doctype)
dist/train-to-hell.html     - do publikacji jako Artifact (bez doctype, opakowuje go serwer)
"""
from pathlib import Path

ROOT = Path(__file__).parent
SRC = ROOT / "src"

JS_ORDER = [
    "core/namespace.js",
    "core/rng.js",
    "data/items.js",
    "data/stations.js",
    "data/people.js",
    "data/upgrades.js",
    "data/meta.js",
    "data/story.js",
    "data/events.js",
    "core/state.js",
    "core/systems.js",
    "art/sprites.js",
    "art/scene.js",
    "art/audio.js",
    "games/minigames.js",
    "ui/ui.js",
    "main.js",
]
CSS_ORDER = ["style.css", "minigames.css"]


def main():
    missing = [p for p in JS_ORDER if not (SRC / "js" / p).exists()]
    missing += [p for p in CSS_ORDER if not (SRC / "css" / p).exists()]
    if missing:
        raise SystemExit("Brakuje plików: " + ", ".join(missing))

    css = "\n".join((SRC / "css" / p).read_text(encoding="utf-8") for p in CSS_ORDER)
    js = "\n".join(
        f"/* --- {p} --- */\n" + (SRC / "js" / p).read_text(encoding="utf-8")
        for p in JS_ORDER
    )
    # Tekst </script> w treści zamknąłby znacznik
    js = js.replace("</script", "<\\/script")

    template = (SRC / "index.template.html").read_text(encoding="utf-8")
    body = template.replace("/*__CSS__*/", css).replace("/*__JS__*/", js)

    local = (
        '<!doctype html>\n<html lang="pl"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">'
        "</head><body>\n" + body + "\n</body></html>\n"
    )
    (ROOT / "train-to-hell.html").write_text(local, encoding="utf-8")
    (ROOT / "dist").mkdir(exist_ok=True)
    (ROOT / "dist" / "train-to-hell.html").write_text(body, encoding="utf-8")
    print(f"OK: {len(local) / 1024:.0f} KB")


if __name__ == "__main__":
    main()
