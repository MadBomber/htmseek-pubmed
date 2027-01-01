# PubMed in HTMseek: manual

With this plugin a collection can have a search that you saved on PubMed as a source. HTMseek reads the RSS feed that PubMed makes of the search: title, abstract, journal, date, authors, DOI and the number in PubMed Central. Later it asks PubMed's own records for the MeSH headings of each article and for where its authors work.

**This plugin needs the biomedical plugin (`htmseek-biomedical`).** HTMseek does not start with PubMed and without it.

This appendix covers what the plugin adds. What holds for every source (schedules, the Sources page, what happens when a document changes) is in HTMseek's manual, on the page *Sources*.

HTMseek's manual is the folder `docs/` of [its repository](https://github.com/MadBomber/htmseek); the pages named here are pages of it.

## What it needs

**The biomedical plugin.** Without it HTMseek stops at the start and says:

> htmseek-pubmed needs the plugin biomedical, which is not installed. Install htmseek-biomedical (docs/managing/plugins.md says how), or take htmseek-pubmed out.

Both come with HTMseek, so there is nothing to do unless somebody left the biomedical plugin out.

**The authors plugin, for where the authors work.** It is not required. Without it the workplaces are not asked for.

**The MeSH vocabulary in the memory, for the headings as tags.** It is imported once; HTMseek's manual says how, on the page *MeSH headings*. Without it the headings are kept with the articles and are no tags.

**Direct access to two servers of NCBI**, and to no other:

| Server | Asked for | How |
|---|---|---|
| `pubmed.ncbi.nlm.nih.gov` | the feed of a saved search, at `/rss/search/…` | one request for a reading |
| `eutils.ncbi.nlm.nih.gov` | the records of articles, by E-utilities (EFetch) | one request for up to 200 articles |

No proxy is used. Where only a proxy leads outside, PubMed cannot be read.

**No account and no e-mail address of yours.** An API key of NCBI is taken where you have one, and is not needed. See *NCBI's rules for E-utilities* below.

## Where it shows

| Place | What you see |
|---|---|
| **Plugins** | A card **PubMed** (`htmseek-pubmed`, source). It lists what you attach (*saved searches*), the enrichers *MeSH headings* and *Affiliations* with what each needs, the facets *PubMed number, Journal, DOI, PubMed Central*, the vocabulary *MeSH*, and *Needs: htmseek-biomedical* |
| **Sources > Attach a source** | The kind **PubMed** |
| **Sources**, panel **Enrichers** | **MeSH headings** and **Affiliations**, where they run |
| **Settings** | A section `pubmed` under *Sources*, headed **PubMed** |
| **Search** | The list **Journal** in the column beside the results, in a collection that has a PubMed source |
| An article's drawer | Links **PubMed number**, **DOI** and **PubMed Central** |

It adds no page, tab, panel, theme or domain of its own.

## Attaching a saved search

1. On PubMed, search for your subject.
2. Under the search box choose **Create RSS**, set the number of items, and copy the link.
3. In HTMseek an administrator opens **Sources**, presses **Attach a source** and chooses **PubMed**.

| Field | Meaning | Default | Limits |
|---|---|---|---|
| **Name** | What the source is called in HTMseek | none | 80 characters; one name once in a collection |
| **RSS link from PubMed** | The link you copied. The hint reads: "On PubMed: search, choose “Create RSS” under the search box, set the number of items, and copy the link." | none | see below |
| **Read it** | How often the feed is read | every day | every 6 hours, every 12 hours, every day, every 3 days, every week |
| **New documents each time, at most** | New articles taken in one reading. What is above the limit comes with the next reading | 50 | 1 to 200 |
| **For this source only** | The settings that the core gives every source, for this one | | see *Settings* |

Press **Add and read it**. The first reading starts at once.

**The link must be a feed of a PubMed search.** It begins with `https://pubmed.ncbi.nlm.nih.gov/rss/search/`, then has the name of the search, and may have a `?` with more after it. Anything else is refused:

> RSS link from PubMed must be a PubMed search feed, such as https://pubmed.ncbi.nlm.nih.gov/rss/search/…

So a link typed into the form cannot make the server ask any other address.

**The same search is one source.** What follows the name of the search in the link does not count. A second source for it in the same collection is refused: "RSS link from PubMed belongs to a source that is already here". To change the number of items, change the link of the source you have.

**The feed has the newest articles only.** How many is part of the link, as you set it on PubMed. Older articles of the search never reach HTMseek, and a busy search with few items can lose articles between two readings. This plugin does not search PubMed itself.

**Any collection will take the source.** The MeSH headings are asked for only in a collection whose domain is biomedical.

## What is kept of an article

An article becomes one document. It is known by its number in PubMed (PMID), so the same article from two searches of a collection is one document.

| Part | From the feed |
|---|---|
| Title | the title of the item |
| Text | the abstract, without the line of the citation above it and the line of links below it. An article without an abstract has its title for a text |
| Address | `https://pubmed.ncbi.nlm.nih.gov/<number>/` |
| Date | the date of the item |
| Authors | their names, as the feed writes them |
| PubMed number, Journal, DOI, PubMed Central | as facets, see below. An article has the last two only where the feed gives them |

An item of the feed without a PubMed number is passed over. An article that the feed has twice is taken once.

## Facets in Search

| Facet | What it holds | Where |
|---|---|---|
| **Journal** | the journal, as the feed names it | a list in the column beside the results, in a collection that has a PubMed source; a click narrows the search to it |
| **PubMed number** | the PMID | a link in the article's drawer, to the article on PubMed |
| **DOI** | the DOI | a link in the drawer, to `https://doi.org/…` |
| **PubMed Central** | the number of the free full text | a link in the drawer, to `https://pmc.ncbi.nlm.nih.gov/articles/…/` |

The search cannot be narrowed by the last three.

## The two enrichers

The feed says neither under which headings an article is filed nor where its authors work. Two enrichers ask PubMed's records for that, after an article is in the memory. The panel **Enrichers** on the Sources page shows each with how far it is, such as *3 of 5 documents, 2 waiting*, and says why it runs.

| Enricher | What it adds | Runs where | The panel says |
|---|---|---|---|
| **MeSH headings** | the headings that PubMed's indexers gave the article, each with its name and its number in MeSH | the collection's domain is biomedical, and it has a PubMed source | "PubMed adds them weeks after an article appears. Runs here because this collection's domain is biomedical and it has a PubMed source." |
| **Affiliations** | for each author, the places of work that the record names | the collection has a PubMed source, and the authors plugin is installed | "Where each author works. Runs here because it has a PubMed source and the authors extension is installed." |

**MeSH headings.** PubMed's indexers often add them weeks after an article appears. An article whose record has none yet is asked about again after 24 hours, and so on until it has some. Where the MeSH vocabulary is in the memory, the headings are tags, and feed what HTMseek's manual describes, on the page *MeSH headings*. Where it is not, the panel says in red: "The vocabulary mesh is not in this database. Its terms are kept, but are no tags." Import the vocabulary, then press **Ask again**.

**Affiliations.** An article is asked about while there is an author of whom no place of work is known. Once PubMed has a record of the article, it is done, also when the record names no place. An article that PubMed has no record of yet is asked about again after 24 hours. Mail addresses in an affiliation are left out. What is done with the places is in the manual of the authors plugin.

An administrator can press **Ask again** to have an enricher look at every document once more.

## Settings

The plugin has one setting of its own. An administrator finds it under **Settings**, in the section `pubmed` (heading **PubMed**), by its key.

| Key | In the source's form | Default | Smallest | Largest | For one source |
|---|---|---|---|---|---|
| `limit` | *New documents each time, at most* | 50 | 1 | 200 | yes |

The same section holds five settings that the core gives every kind of source, each of which one source can have its own value of under **For this source only**: `when_changed` (default *keep a version*), `when_deleted` (default *keep*), `reading_minutes` (60), `reading_megabytes` (100) and `relook_limit` (500). HTMseek's manual explains them, on the page *Sources*.

There is no setting for the wait between requests. An API key is no setting either: it stays in the environment, see below.

## NCBI's rules for E-utilities

NCBI limits how often its services may be asked, and offers an API key for more. This is what the plugin does about each point. It was written for a limit of three requests in a second without a key.

| Point | What the plugin does |
|---|---|
| **Request rate** | One request at a time to a server, and the next one 0.35 seconds after the last answer came, at the earliest. The feed and the records are on two servers, each with a line of its own. The line is kept within one process of HTMseek: where the jobs run in several processes, each keeps its own |
| **API key** | The one in the environment variable `NCBI_API_KEY`, where there is one. It goes with the requests to E-utilities only, in the form and never in the address, and is shown on no page |
| **E-mail address** | Never yours. NCBI asks for the address of who develops a program: `email=`, with each request to E-utilities. It is `Htmseek::Pubmed::Asker::CONTACT` |
| **Name of the tool** | `tool=htmseek-pubmed`, with each request to E-utilities. Every request, also that for the feed, carries the core setting `user_agent` (default `web-page-reader/1.0`) as its User-Agent. Put nothing private in it |
| **Large requests** | The numbers of up to 200 articles go in one request, sent as a form (POST) |
| **What is sent** | To the feed: the link you gave. To E-utilities: `db=pubmed`, `retmode=xml`, the PubMed numbers, and the three above. Nothing about the installation or its users but the key, which NCBI knows to be yours |
| **A refusal** | See the next section. The plugin does not try a refused request again by itself, and does not read how long a refusal asks to wait |

### A key of your own

You can do without one. With a key NCBI counts your requests by the key and allows ten in a second. The plugin does not get faster by it: it keeps to fewer than three. A key helps where other programs at your address ask NCBI too, and use up what it allows without one.

1. Sign in to [NCBI](https://www.ncbi.nlm.nih.gov/account/), open **Account settings** and press **Create an API Key** under **API Key Management**.
2. Give it to HTMseek as `NCBI_API_KEY` in the environment of its jobs, where its other passwords and keys are.
3. Start HTMseek again.

Treat it like a password. With a key that NCBI does not know, the panel **Enrichers** says that PubMed could not be asked and that the server answered 400. No real key was at hand when this was written, so this was tried with a made-up server only.

## What a reading costs

**The reading itself is one request**, for the feed. All its articles come with it. Up to 50 new ones are taken; the result of the reading says of the others that they are *left for the next time*. A feed of 100 new articles is in after two readings: wait for the schedule, or press **Read now**. The feed may be up to 20 million bytes, and PubMed has 30 seconds to connect or to send more, and 120 seconds for the whole feed.

**The enrichers ask after an import ends, and once an hour.** Each asks by itself, for the articles of one source at a time, 200 in one request. So 50 new articles cost two requests where both enrichers run, one for each. PubMed has 60 seconds to connect or to send more, and 300 seconds for the whole answer.

**Every day after that**, the articles that still have no MeSH headings are asked about again, 200 in one request. A collection of 1,000 articles of which 300 have no headings costs at least two requests a day for that.

**What the models do.** The plugin asks no model anything. Each article that is stored goes through the steps that every document goes through: the models make the embedding, tags, propositions and entities of it. That is the core's work and by far the longer part. The box on the right of the Sources page says how long what waits will take.

## When PubMed refuses or cannot be reached

### The feed

The reading fails, and its result begins with **PubMed could not be read:**, followed by what went wrong. Nothing is stored of that reading, and nothing is taken for deleted.

| After "PubMed could not be read:" | What it means | What to do |
|---|---|---|
| "… answered that it is asked too often" | PubMed answered 429: too many requests | Read the source less often. See whether other programs at your address ask NCBI too |
| "… could not be read: the server answered 500" (or another code from 500 on) | PubMed has trouble of its own | Wait |
| "… could not be read: …" with another reason | No connection, or no answer in time | Look at the network of the server; then **Read now** |
| "… is not there" | PubMed answered 404 or 410: it does not know this feed any more | Make the RSS link on PubMed again and put it in under **Change** |
| "… answered 403" (or another code) | PubMed refuses this request | Wait. If it lasts, NCBI may have blocked your address |
| "… leads to another server, …" | The link redirects away from PubMed | Make the RSS link again |
| "… is too large" | The feed is longer than 20 million bytes | Set fewer items in the link |
| anything else | What came was not a feed that can be read | **Read now**; if it lasts, make the RSS link again |

The source is read again at its next time. When it failed more than once in a row, the Sources page says "… could not be read N times in a row", and after each failure the pause is twice as long, up to a day, or up to the source's own time where that is longer. **Read now** tries at once and ends that.

### The records

Nothing fails for the reader: the articles are in the memory and can be found. In the panel **Enrichers**, the enricher shows in red **PubMed could not be asked:**, followed by what went wrong, in the same words as above. Its articles stay *waiting* and are asked about again an hour later at the earliest.

This is so for every kind of trouble with E-utilities: a refusal for asking too often, an error of the server, no connection, an answer of more than 100 million bytes, or an answer that is no XML.

**After an update of the plugin.** After an update that brings another version of the plugin, each source of this kind asks once more, at its next reading, for what it could not take before.

## Articles that leave the feed

An article that is no longer in the feed is not taken for deleted. A feed never lists all the articles of its search, so nothing can be concluded from one that is missing. The setting **When deleted** has no effect on a PubMed source.

An article whose title, abstract, journal, date, authors, DOI or number in PubMed Central is another in the feed is looked at again. Where its text is another, **When changed** decides what happens to the old text.

## Removing the source, leaving the plugin out

**Remove the source** is at the bottom of **Change**. The page says: "Its documents stay in the collection. Those that still wait, and that no other source has, are given up." When the collection has no PubMed source left, the two enrichers do not run there any more.

**Leaving the plugin out** (`HTMSEEK_PLUGINS=plugins:-pubmed`) needs a restart of the web server and of the jobs. Then:

- the Sources page and the Plugins page say at the top: "htmseek-pubmed is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-pubmed). Its sources are not read.";
- the Plugins page also names the sources: "The plugin of pubmed sources is not installed: … is not read.";
- a saved search in the list of sources has the kind `pubmed`, its next reading reads "plugin not installed", and **Read now** cannot be pressed;
- the articles that were read stay in the collection;
- the two enrichers do not run, and the kind **PubMed**, the section `pubmed` of the settings and the list **Journal** are not offered.

The core's manual says that its sources are not read until the plugin is loaded again (the page *Plugins*).

**Leaving the biomedical plugin out alone** (`plugins:-biomedical`) is not possible while PubMed is loaded: HTMseek does not start, with the sentence at the top of this page. Leave out both, or neither.

## An installation from before there were collections

The plugin brings one command for an administrator at the server, `bin/rails htmseek:adopt`. It takes the feeds and articles of an installation from before there were collections over into one collection: the feeds become sources, the articles documents. The old file of feeds and articles is only read, and the command can be run again. The collection it makes is called *Down syndrome research*, at `/c/down-syndrome-research`, with the biomedical domain and open to everybody, whatever the feeds search for.

## What is not built

- **No search on PubMed.** Only the feed of a search that you saved there is read, so only its newest articles arrive. There is no way to fetch the older ones of a search.
- **No full text.** The number in PubMed Central is a link, and the text behind it is not read.
- **No waiting as a refusal asks.** After "asked too often" the plugin tries at its own times: the source's next reading, or an hour later for the records.
- **No setting for the wait between requests.** It is 0.35 seconds.
- **No end to asking for headings.** An article that PubMed's indexers never file is asked about once a day for as long as it is in the collection.
- **Headings by their names only.** What a record says more of a heading, such as its qualifiers and whether it is a main subject of the article, is not kept.
- **Records of articles only.** Where PubMed's answer holds another kind of record for a number, that counts as no record, and the article is asked about again every day.
- **Nothing else of a record.** Keywords, kinds of publication, grants and references are not taken.
- **The Settings page names the setting by its key**, `limit`, not by a title.
