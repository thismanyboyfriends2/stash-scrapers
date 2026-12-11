# Stash Scrapers

Scraper definitions that Stash installs from this repo's source index to fill in metadata for its library.

## Language

**Scraper**:
A YAML definition, optionally with a script, that Stash runs to return a fragment of metadata for the user to review. It is given only its input fragment, never a connection back to Stash.
_Avoid_: plugin (a different Stash extension point)

**Plugin**:
A Stash extension that runs tasks or hooks with a connection back to Stash, meant for acting on the library rather than returning metadata.
_Avoid_: scraper

**Image**:
A still-image item in the Stash library, which can have Performers attached.
_Avoid_: picture, photo, image file

**Performer image**:
The profile picture shown for a Performer, set from an Image or a URL.
_Avoid_: profile pic, avatar, headshot

**Post**:
An item on a creator's OnlyFans page, with text and attached media, addressed by a post URL. A Post is not a Stash entity: a scraper turns it into a Scene or an Image, according to which one the user is scraping.
_Avoid_: tweet (a different site's item), scene (the Stash record a Post can become)

**Fragment**:
The partial record of a Scene, Performer, Image, etc. that Stash passes to a Scraper as input and expects back as output.
_Avoid_: payload, input object
