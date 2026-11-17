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

def to_py_repl(go_repl):
    # Go's $1/$2 back-references become Python's \1/\2 for these checks.
    return re.sub(r"\$(\d)", r"\\\1", go_repl)

# Scene and Image go through the Coomer JSON API, with the FansDB rewrite.
for entry in doc["sceneByURL"]:
    assert entry["action"] == "scrapeJson", "sceneByURL action must be scrapeJson"
assert doc["sceneByFragment"]["action"] == "scrapeJson"
assert doc["imageByURL"][0]["action"] == "scrapeJson"

rewrites = [
    doc["sceneByURL"][0]["queryURLReplace"]["url"][0],
    doc["sceneByFragment"]["queryURLReplace"]["url"][0],
    doc["imageByURL"][0]["queryURLReplace"]["url"][0],
]

# Usernames with '-' or '.' must come through the rewrite whole.
users = ["someuser", "some-user", "john.doe"]
post_id = "123456789"
for rewrite in rewrites:
    for user in users:
        sample = f"https://onlyfans.com/{post_id}/{user}"
        got = re.sub(rewrite["regex"], to_py_repl(rewrite["with"]), sample)
        want = f"https://coomer.st/api/v1/onlyfans/user/{user}/post/{post_id}"
        assert got == want, f"URL rewrite of {sample!r} gave {got!r}, want {want!r}"

# Studio name: the whole user name, plus " (OnlyFans)", in both Scene and Image.
studio_specs = [
    doc["jsonScrapers"]["sceneScraper"]["scene"],
    doc["jsonScrapers"]["imageScraper"]["image"],
]
for spec in studio_specs:
    studio_regex = spec["Studio"]["Name"]["postProcess"][0]["replace"][0]
    for user in users:
        studio = re.sub(studio_regex["regex"], to_py_repl(studio_regex["with"]), user)
        assert studio == f"{user} (OnlyFans)", f"studio of {user!r} gave {studio!r}"

print("scraper YAML checks passed")
PY

echo "OnlyFansAll checks passed"
