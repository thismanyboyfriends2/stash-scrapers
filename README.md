# Stash Scrapers

A collection of scrapers for [Stash](https://stashapp.cc/).

## Installation

1. Go to **Settings** > **Metadata Providers**
2. Click **Available Scrapers** > **Add Source**
3. Enter the source URL:
   ```
   https://thismanyboyfriends2.github.io/stash-scrapers/main/index.yml
   ```
4. Click **Confirm**

The scrapers will appear in the Available Scrapers list.

## Scrapers

| Scraper | Description |
|---------|-------------|
| **Boobpedia TMB** | Scrapes Performers from boobpedia.com, by name search or page URL. Started from the official CommunityScrapers Boobpedia scraper, adding death date, tattoos, piercings and StashDB-style ethnicity values. |
| **Cruel Girlfriend** | Scrapes scenes and galleries from cruelgf.com. Extracts title, date, description, tags, performers (from page title), and cover image. Supports both direct clip URLs and ThePornDB-style `.html` URLs. |
| **Cum Eating Cuckolds** | Scrapes scenes from cumeatingcuckolds.com. Extracts title, description, date, performer(s), cover image, and site code from the page's embedded schema.org JSON-LD data. Supports both public `/tour/updates/` and subscriber `/subscriber/fiction/` scene URLs. |
| **MeanBitches** | Scrapes scenes and galleries from megasite.meanworld.com. Supports URL scraping, scene search, and metadata enrichment. |
| **OnlyFansAll** | One OnlyFans package for Performers, Scenes and Images. Scenes and Images come from a post URL (`onlyfans.com/<postid>/<user>`), read from the Coomer archive, so they need no Chrome or login, but only work for posts Coomer has archived. Performers come from OnlyFans profile pages (display name as alias, bio, profile image, linked URLs) and need a CDP Chrome. Scene and Image logic is copied from FansDB's OnlyFans (Coomer) scraper. |
| **OnlyFans Performer Scraper** | Deprecated: superseded by OnlyFansAll. Kept for one release, then removed. Scrapes performer metadata from OnlyFans profile pages. |
| **Performer Image Scraper** | Utility scraper that sets the currently viewed image as the attached performer's profile picture. Requires exactly one performer to be tagged on the image. |

## Dependencies

### MeanBitches

Requires Python packages: `requests`, `beautifulsoup4`, `lxml`

### OnlyFansAll

Scenes and Images are read from `coomer.st` and need no Chrome and no login, but depend on Coomer being up and having archived the post. Performers use Chrome DevTools Protocol (CDP) for JavaScript rendering, so the Chrome path must be set (see below).

### OnlyFans Performer Scraper

Requires Chrome DevTools Protocol (CDP) for JavaScript rendering. Configure the Chrome path in Stash:

1. Go to **Settings** > **System**
2. Set **Chrome CDP path** to your Chrome/Chromium executable, e.g.:
   - Windows: `C:\Program Files\Google\Chrome\Application\chrome.exe`
   - Linux: `/usr/bin/chromium`
   - macOS: `/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`

### Performer Image Scraper

Requires `py_common` from CommunityScrapers. Add this source to Stash:
```
https://stashapp.github.io/CommunityScrapers/stable/index.yml
```

No other setup is needed, even when Stash has authentication enabled: the scraper reads Stash's API key and port from Stash's own `config.yml`. If you've already set `api_key` in py_common's `config.ini`, that's used as a fallback. If authentication is on but no API key exists yet, generate one in Stash under **Settings → Security**.

Run the tests with `python3 -m unittest test_performer_image_scraper.py` from the scraper's directory.

## Licence

[AGPL-3.0](LICENCE)
