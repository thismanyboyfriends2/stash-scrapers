#!/bin/bash
# Checks the OnlyFansAll package. It is one package, OnlyFansAll, holding two YAML
# files, because Stash allows one driver per scraper file:
#   posts YAML: Scene and Image through the Coomer JSON API, Coomer headers, no CDP.
#   performer YAML: Performer profile scrape through CDP, no Coomer headers.
# The Coomer URL rewrite and Studio regex must behave on sample post URLs.
# Run from anywhere: tests/onlyfans-all_test.sh
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/_site/onlyfans-all-check"
pkg="$root/scrapers/OnlyFansAll"
posts="$pkg/OnlyFansAll.yml"
performer="$pkg/OnlyFansAll-performer.yml"
fixture="$root/tests/onlyfans-all-coomer-post.json"

fail(){ echo "FAIL: $1" >&2; exit 1; }

rm -rf "$out"
(cd "$root" && ./build_site.sh "$out") > /dev/null || fail "build_site.sh exited non-zero"

grep -q '^- id: OnlyFansAll$' "$out/index.yml" || fail "index.yml has no '- id: OnlyFansAll' entry"
[ "$(grep -c '^- id: OnlyFansAll' "$out/index.yml")" -eq 1 ] || fail "index.yml must list exactly one OnlyFansAll package"
grep -q '^  name: OnlyFansAll$' "$out/index.yml" || fail "index.yml entry name is not OnlyFansAll"

zip="$out/OnlyFansAll.zip"
[ -f "$zip" ] || fail "OnlyFansAll.zip not written"
names=$(unzip -Z1 "$zip")
echo "$names" | grep -qx 'OnlyFansAll.yml' || fail "zip does not contain OnlyFansAll.yml"
echo "$names" | grep -qx 'OnlyFansAll-performer.yml' || fail "zip does not contain OnlyFansAll-performer.yml"
! echo "$names" | grep -qx 'package' || fail "zip should not contain the package marker file"

[ -f "$posts" ] || fail "$posts missing"
[ -f "$performer" ] || fail "$performer missing"
[ ! -e "$root/scrapers/OnlyFansAll.yml" ] || fail "old scrapers/OnlyFansAll.yml is still present"

python3 -I - "$posts" "$performer" "$fixture" <<'PY' || fail "scraper YAML checks failed"
import datetime
import re
import subprocess
import sys

import yaml


def load(path):
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    return yaml.safe_load(text), text


posts, posts_text = load(sys.argv[1])
performer, performer_text = load(sys.argv[2])

# Each YAML needs its own name and the Last Updated line.
for text in (posts_text, performer_text):
    assert re.search(r"^# Last Updated 2026-11-17$", text, re.M), "missing '# Last Updated 2026-11-17'"
assert posts["name"] and performer["name"], "both YAMLs need a name"
assert posts["name"] != performer["name"], "both YAMLs have the same name"

# Posts YAML: Scene and Image through Coomer, no CDP, no performer scrape.
for key in ("sceneByURL", "sceneByFragment", "imageByURL"):
    assert key in posts, f"posts YAML missing top-level key {key}"
assert "performerByURL" not in posts, "posts YAML must not hold the performer scrape"
assert "useCDP" not in posts["driver"], "posts YAML driver must not use CDP"
assert "sleep" not in posts["driver"], "posts YAML driver must not set sleep"
referers = [h["Value"] for h in posts["driver"]["headers"] if h["Key"] == "Referer"]
assert referers == ["https://coomer.st"], "posts YAML needs the coomer.st Referer header"

# Performer YAML: the CDP profile scrape, with no Coomer headers.
assert performer["performerByURL"][0]["action"] == "scrapeXPath"
assert performer["performerByURL"][0]["scraper"] == "performerScraper"
assert "performerScraper" in performer["xPathScrapers"]
assert performer["driver"]["useCDP"] is True, "performer YAML driver must use CDP"
assert "headers" not in performer["driver"], "performer YAML must not carry Coomer headers"
assert "sceneByURL" not in performer, "performer YAML must not hold Scene actions"

def to_py_repl(go_repl):
    # Go's $1/$2 back-references become Python's \1/\2 for these checks.
    return re.sub(r"\$(\d)", r"\\\1", go_repl)

for entry in posts["sceneByURL"]:
    assert entry["action"] == "scrapeJson", "sceneByURL action must be scrapeJson"
assert posts["sceneByFragment"]["action"] == "scrapeJson"
assert posts["imageByURL"][0]["action"] == "scrapeJson"

rewrites = [
    posts["sceneByURL"][0]["queryURLReplace"]["url"][0],
    posts["sceneByFragment"]["queryURLReplace"]["url"][0],
    posts["imageByURL"][0]["queryURLReplace"]["url"][0],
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
    posts["jsonScrapers"]["sceneScraper"]["scene"],
    posts["jsonScrapers"]["imageScraper"]["image"],
]
for spec in studio_specs:
    studio_regex = spec["Studio"]["Name"]["postProcess"][0]["replace"][0]
    for user in users:
        studio = re.sub(studio_regex["regex"], to_py_repl(studio_regex["with"]), user)
        assert studio == f"{user} (OnlyFans)", f"studio of {user!r} gave {studio!r}"

# Scene and Image fields run against the anonymised Coomer post in the fixture.
# jq stands in for Stash's gjson: a plain path becomes .a.b, and the multipath
# [a,b]|@tostr becomes [.a,.b]|tojson. This checks the YAML's selectors and
# postProcess steps on sample data; it does not run Stash or gjson itself.
fixture = sys.argv[3]

GO_DATE_LAYOUT = "2006-01-02T15:04:05"

def gjson_to_jq(selector):
    m = re.fullmatch(r"\[([A-Za-z0-9_.,]+)\]\|@tostr", selector)
    if m:
        return "[" + ",".join("." + p for p in m.group(1).split(",")) + "]|tojson"
    assert re.fullmatch(r"[A-Za-z0-9_.]+", selector), f"selector {selector!r} is not a plain or multipath path"
    return "." + selector

def jq_value(selector):
    out = subprocess.run(["jq", "-j", gjson_to_jq(selector), fixture],
                         check=True, capture_output=True, text=True)
    return out.stdout

def apply_post(value, steps):
    for step in steps or []:
        if "replace" in step:
            for r in step["replace"]:
                value = re.sub(r["regex"], to_py_repl(r["with"]), value)
        elif "parseDate" in step:
            # PyYAML reads the unquoted layout as a datetime; Stash reads it as a Go layout.
            layout = str(step["parseDate"]).replace(" ", "T")
            assert layout == GO_DATE_LAYOUT, f"parseDate layout {layout!r} is not handled"
            value = datetime.datetime.strptime(value, "%Y-%m-%dT%H:%M:%S").strftime("%Y-%m-%d")
        else:
            raise AssertionError(f"unhandled postProcess step {step!r}")
    return value

def scrape(entry):
    return apply_post(jq_value(entry["selector"]), entry.get("postProcess"))

expected = {
    "Title": "Sample post title",
    "Details": "Sample post caption.",
    "Date": "2020-06-14",
    "Studio": "some-user (OnlyFans)",
    "URLs": "https://onlyfans.com/10000001/some-user",
}

scene_spec = posts["jsonScrapers"]["sceneScraper"]["scene"]
image_spec = posts["jsonScrapers"]["imageScraper"]["image"]
for label, spec in (("sceneScraper scene", scene_spec), ("imageScraper image", image_spec)):
    assert "URLs" in spec, f"{label} has no URLs field (post URL not mapped)"
    got = {
        "Title": scrape(spec["Title"]),
        "Details": scrape(spec["Details"]),
        "Date": scrape(spec["Date"]),
        "Studio": scrape(spec["Studio"]["Name"]),
        "URLs": scrape(spec["URLs"]),
    }
    for field, want in expected.items():
        assert got[field] == want, f"{label} {field}: got {got[field]!r}, want {want!r}"

print("scraper YAML checks passed")
PY

echo "OnlyFansAll checks passed"
