#!/bin/bash
# Checks the OnlyFansAll scraper: it packages as OnlyFansAll under build_site.sh,
# its YAML has the expected actions, and its Coomer URL rewrite and Studio regex
# behave on a sample post URL. Run from anywhere: tests/onlyfans-all_test.sh
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/_site/onlyfans-all-check"
scraper="$root/scrapers/OnlyFansAll.yml"

fail() { echo "FAIL: $1" >&2; exit 1; }

rm -rf "$out"
(cd "$root" && ./build_site.sh "$out") > /dev/null || fail "build_site.sh exited non-zero"

grep -q '^- id: OnlyFansAll$' "$out/index.yml" || fail "index.yml has no '- id: OnlyFansAll' entry"
grep -q '^  name: OnlyFansAll$' "$out/index.yml" || fail "index.yml entry name is not OnlyFansAll"
[ -f "$out/OnlyFansAll.zip" ] || fail "OnlyFansAll.zip not written"
unzip -l "$out/OnlyFansAll.zip" | grep -q 'OnlyFansAll.yml' || fail "zip does not contain OnlyFansAll.yml"

[ -f "$scraper" ] || fail "$scraper missing"

python3 -I - "$scraper" <<'PY' || fail "scraper YAML checks failed"
import re
import sys

import yaml

with open(sys.argv[1], encoding="utf-8") as fh:
    doc = yaml.safe_load(fh)

for key in ("performerByURL", "sceneByURL", "sceneByFragment", "imageByURL"):
    assert key in doc, f"missing top-level key {key}"

# Performer logic stays the existing CDP profile scrape.
assert doc["performerByURL"][0]["action"] == "scrapeXPath"
assert doc["performerByURL"][0]["scraper"] == "performerScraper"
assert "performerScraper" in doc["xPathScrapers"]

# Scene and Image go through the Coomer JSON API, with the FansDB rewrite.
rewrite = None
for entry in doc["sceneByURL"]:
    assert entry["action"] == "scrapeJson", "sceneByURL action must be scrapeJson"
    rewrite = entry["queryURLReplace"]["url"][0]
assert rewrite is not None
assert doc["sceneByFragment"]["action"] == "scrapeJson"
assert doc["imageByURL"][0]["action"] == "scrapeJson"

pattern = rewrite["regex"]
replacement = rewrite["with"]
sample = "https://onlyfans.com/123456789/someuser"
# Go's $1/$2 back-references become Python's \1/\2 for this check.
py_repl = re.sub(r"\$(\d)", r"\\\1", replacement)
got = re.sub(pattern, py_repl, sample)
want = "https://coomer.st/api/v1/onlyfans/user/someuser/post/123456789"
assert got == want, f"URL rewrite gave {got!r}, want {want!r}"

# Studio name: first word of the user, plus " (OnlyFans)".
scene = doc["jsonScrapers"]["sceneScraper"]["scene"]
studio_regex = scene["Studio"]["Name"]["postProcess"][0]["replace"][0]
studio_with = re.sub(r"\$(\d)", r"\\\1", studio_regex["with"])
studio = re.sub(studio_regex["regex"], studio_with, "someuser")
assert studio == "someuser (OnlyFans)", f"studio gave {studio!r}"

print("scraper YAML checks passed")
PY

echo "OnlyFansAll checks passed"
