#!/bin/bash
# Checks the boobpedia-tmb scraper: it builds into index.yml, and its performer XPath
# fields run against a saved Boobpedia page (tests/boobpedia-tmb-anna-nicole-smith.htm,
# a trimmed real page).
# lxml stands in for Stash's XPath engine; the check does not run Stash itself.
# Run from anywhere: tests/boobpedia-tmb_test.sh
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/_site/boobpedia-tmb-check"
yml="$root/scrapers/boobpedia-tmb.yml"
fixture="$root/tests/boobpedia-tmb-anna-nicole-smith.htm"

fail(){ echo "FAIL: $1" >&2; exit 1; }

rm -rf "$out"
(cd "$root" && ./build_site.sh "$out") > /dev/null || fail "build_site.sh exited non-zero"
[ -f "$yml" ] || fail "$yml missing"
[ "$(grep -c '^- id: boobpedia-tmb$' "$out/index.yml")" -eq 1 ] || fail "index.yml must list exactly one '- id: boobpedia-tmb' entry"
[ -f "$out/boobpedia-tmb.zip" ] || fail "boobpedia-tmb.zip not written"

if python3 -I -c 'import lxml, yaml' 2>/dev/null; then
  py=(python3 -I)
else
  py=(uv run --quiet --with lxml --with pyyaml python -I)
fi

"${py[@]}" - "$yml" "$fixture" <<'PY' || fail "scraper YAML checks failed"
import datetime
import re
import sys

import yaml
from lxml import html

with open(sys.argv[1], encoding="utf-8") as fh:
    scraper = yaml.safe_load(fh)
tree = html.parse(sys.argv[2])
fields = scraper["xPathScrapers"]["performerScraper"]["performer"]

# Everything the official CommunityScrapers Boobpedia.yml fills in is still here.
official = ["Name", "Birthdate", "Ethnicity", "EyeColor", "Height", "Weight", "Measurements",
            "FakeTits", "HairColor", "CareerStart", "CareerEnd", "Aliases", "Images", "URLs",
            "Details", "Country"]
for f in official:
    assert f in fields, f"official field {f} is missing"
for f in ("DeathDate",):
    assert f in fields, f"new field {f} is missing"
assert scraper["performerByURL"][0]["action"] == "scrapeXPath"
assert "performerByName" in scraper, "search by name is missing"
assert "boobpedia.com/boobs/" in scraper["performerByURL"][0]["url"]
assert "query.search" in str(scraper["jsonScrapers"]["performerSearch"])

def repl(go):
    return re.sub(r"\$(\d)", r"\\\1", go)

def scrape(spec):
    if isinstance(spec, str):
        spec = {"selector": spec}
    nodes = []
    for part in spec["selector"].split(" | "):
        nodes += tree.xpath(part)
    texts = [n if isinstance(n, str) else n.text_content() for n in nodes]
    texts = [t.replace("\xa0", " ") if False else t for t in texts]
    if not texts:
        return ""
    value = spec["concat"].join(texts) if "concat" in spec else texts[0]
    for step in spec.get("postProcess", []):
        if "replace" in step:
            for r in step["replace"]:
                value = re.sub(r["regex"], repl(r["with"]), value)
        elif "map" in step:
            value = step["map"].get(value, value)
        elif "parseDate" in step:
            assert step["parseDate"] == "January 2 2006", "unhandled date layout"
            value = datetime.datetime.strptime(value, "%B %d %Y").strftime("%Y-%m-%d")
        else:
            raise AssertionError(f"unhandled postProcess step {step!r}")
    return value

def check(field, want):
    got = scrape(fields[field])
    assert got == want, f"{field}: got {got!r}, want {want!r}"

# Official fields still fill in.
check("Name", "Anna Nicole Smith")
check("Birthdate", "1967-11-28")
check("Ethnicity", "Caucasian")
check("Country", "United States of America")
check("FakeTits", "Fake")

# New fields.
check("DeathDate", "2007-02-08")

# Hair colour keeps only the first colour, mapped to StashDB's values.
check("HairColor", "Blonde")
hair = [s["map"] for s in fields["HairColor"].get("postProcess", []) if "map" in s]
assert len(hair) == 1, "HairColor needs one map step"
for src, dst in {"Brown": "Brunette", "Blond": "Blonde", "Gray": "Grey"}.items():
    assert hair[0].get(src) == dst, f"HairColor map: {src} should map to {dst}"

# Ethnicity maps to StashDB values; unmatched values pass through.
eth = fields["Ethnicity"]["postProcess"]
maps = [s["map"] for s in eth if "map" in s]
assert len(maps) == 1, "Ethnicity needs one map step"
m = maps[0]
for src, dst in {"White": "Caucasian", "Latina": "Latin", "Hispanic": "Latin", "Biracial": "Mixed"}.items():
    assert m.get(src) == dst, f"Ethnicity {src!r} should map to {dst!r}, got {m.get(src)!r}"
assert "Martian" not in m, "unmatched values must pass through unmapped"

print("boobpedia-tmb YAML checks passed")
PY

echo "boobpedia-tmb checks passed"
