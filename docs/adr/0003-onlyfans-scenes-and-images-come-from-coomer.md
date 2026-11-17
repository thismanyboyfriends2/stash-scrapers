# OnlyFans Scenes and Images are scraped from the Coomer archive, not onlyfans.com

The combined `OnlyFansAll` scraper returns Performers by scraping onlyfans.com profile pages through CDP, but returns Scenes and Images by rewriting a post URL (`onlyfans.com/<postid>/<user>`) into a Coomer API call (`coomer.st/api/v1/onlyfans/user/<user>/post/<postid>`) and reading the JSON. This is the route FansDB's `OnlyFans` scene scraper already uses.

Post pages on onlyfans.com need a logged-in session for most content, and the scraper is deliberately given no credentials. Coomer's JSON needs none.

## Considered Options

- **CDP page scrape of the post on onlyfans.com.** Rejected: it works only if the CDP browser is logged in, and subscription-only creators fail silently.
- **The OnlyFans API directly.** Rejected: it needs signed requests and credentials, which a scraper must not hold.
- **Fork FansDB's `OnlyFans` scraper.** Rejected: it adds upstream drift to track for a very small YAML file. We copy the scene logic and credit FansDB instead.

## Consequences

- Scenes and Images only scrape for Posts Coomer has archived, and break if Coomer is down or changes its API.
- The one scraper depends on two unrelated sites: onlyfans.com for Performers and Coomer for Posts.
- Package ID is `OnlyFansAll`, so it doesn't collide with FansDB's `OnlyFans` package. `onlyfans-performer` is kept for one release, then removed.
- Image and Scene output are the same post-level fields: Title, Details, Date, URLs (the post URL, `https://onlyfans.com/<postid>/<user>`, built from the JSON's `post.id` and `post.user`), and Studio as `<user> (OnlyFans)`. No Performer, no Tags, and no per-picture matching.
- Stash's Image scrape result has no image-file field (the documented fields are Code, Date, Details, Performers, Photographer, Rating, Studio, Tags, Title and URLs), so `imageByURL` cannot return the image itself. The post's media paths (`file`, `attachments`, `previews`) are in the Coomer JSON but are not mapped.
- One package, two YAML files (`scrapers/OnlyFansAll/`): Stash allows one driver per scraper file, so Performers (CDP) and Scenes and Images (Coomer headers, no CDP) cannot share a file. Both files ship in the one `OnlyFansAll` package.
