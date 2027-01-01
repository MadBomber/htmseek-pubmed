# htmseek-pubmed

**This gem is a plugin for [HTMseek](https://github.com/MadBomber/htmseek)**, a Rails application that reads documents into an [HTM](https://github.com/MadBomber/htm) memory and lets you search them. It adds saved PubMed searches as a source.

With this plugin a collection can have a search on [PubMed](https://pubmed.ncbi.nlm.nih.gov) as a source. You search there, choose *Create RSS* under the search box, and give HTMseek the link. Then:

- **The articles of the feed** are read on a schedule: title, abstract, journal, date, authors, DOI and the number in PubMed Central. An article without an abstract has its title for a text.
- **The MeSH headings** of an article are asked for later, from PubMed's own records, in collections whose domain is biomedical. PubMed's indexers often add them weeks after an article appears, so an article without any is asked about again.
- **Where the authors work** is asked for in the same way, where HTMseek's authors plugin is installed. Mail addresses in an affiliation are left out.

A feed holds only the newest articles of its search, up to the number set in the link. An article that is no longer in it is not taken for deleted. How to attach a search, and what to be careful with, is in HTMseek's manual, under *Sources*.

What you see of it in HTMseek, what it asks of NCBI, and what a refusal means, is in [the manual of this plugin](docs/manual.md).

## What it asks of PubMed

Two addresses, and no others:

- `https://pubmed.ncbi.nlm.nih.gov/rss/search/…`, the feed of a saved search. An address that is not of this form is refused when the source is attached, so a link typed into the form cannot make the server ask anything else.
- `https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi`, with the numbers of up to 200 articles, for their records.

It waits 0.35 seconds between two requests, as PubMed allows three in a second without a key. With each request for records it sends the name of this program (`tool=htmseek-pubmed`) and the address of its developer where one is set (`email`, `Htmseek::Pubmed::Asker::CONTACT`), as NCBI asks of every program. It sends nothing about the installation or its users; a test holds the request to that.

Who has an API key of NCBI gives it in the environment variable `NCBI_API_KEY`. It is not needed, and the plugin asks no faster with it. [The manual](docs/manual.md) says when it helps.

## It needs the biomedical plugin

The articles are read as the biomedical domain reads them, and the MeSH headings are a step of that domain. So this gem depends on [htmseek-biomedical](https://github.com/MadBomber/htmseek-biomedical) and declares it (`plugin.needs "biomedical"`): HTMseek does not start with this plugin and without that one, and says which to install.

## Which HTMseek

HTMseek is an application and no gem, so this gem cannot name it as a dependency. Its version says which: the first two numbers are HTMseek's, so 0.4.x is for HTMseek 0.4, and HTMseek does not start with a plugin of another 0.x. The third number is this gem's own. Version 0.4.0 is built against HTMseek 0.4.0 on htm 0.4.1. It uses only what HTMseek's guide lists as public (`docs/writing-plugins/api.md` there), and `test/names_test.rb` holds it to that.

It needs Ruby 4.1 or later, as HTMseek does, and REXML.

## Installing

HTMseek's own `Gemfile` names this gem, in its group `plugins`. So an installation of HTMseek has it after

```sh
bundle install
```

and there is nothing else to do: **Plugins** in HTMseek lists *PubMed*, and **Sources** offers it.

The released versions are on [rubygems.org](https://rubygems.org/gems/htmseek-pubmed), and [CHANGELOG.md](CHANGELOG.md) says what each brought. For one of them in place of this repository the line is `gem "htmseek-pubmed", "~> 0.4.0"`.

To run HTMseek without it, say so: `HTMSEEK_PLUGINS=plugins:-pubmed`. The word `plugins` stands for all that comes with HTMseek. Its manual has the rest, under *Managing > Plugins*.

## Settings

An administrator finds it in HTMseek under **Settings > PubMed**. It can be set for one source as well.

| Setting | Default | |
|---|---|---|
| New articles in one reading | 50 | From 1 to 200. What is above the limit comes with the next reading |

## An installation from before there were collections

`bin/rails htmseek:adopt` takes the feeds and articles of such an installation over into one collection: the feeds become sources, the articles documents, and the memories stay as they are. It can be done again. HTMseek's manual says how, under *Running > Moving*. The collection it makes is always called *Down syndrome research*, with the address `/c/down-syndrome-research`, whatever the feeds search for; the name can be changed afterwards.

## Working on it

Clone it beside a checkout of HTMseek, and have HTMseek take the plugin from your folder and not from its bundle:

```sh
git clone https://github.com/MadBomber/htmseek.git
git clone https://github.com/MadBomber/htmseek-pubmed.git
cd htmseek
HTMSEEK_PLUGINS=plugins:../htmseek-pubmed bin/dev
```

`plugins` stands for all that comes with HTMseek, its folder `plugins/` and the plugin gems of its bundle. A plugin in a folder is taken before the gem of the same name, so this is HTMseek as it is, with PubMed from your folder.

This folder's own `Gemfile` is for whoever runs `bundle install` here; the tests do not use it. It fetches `htmseek-biomedical` from its repository until that is on rubygems.org.

### Tests

The tests run inside HTMseek, with HTMseek's gems, as they use its contracts (`Htmseek::Contracts`). They are HTMseek's own tasks, run in its folder and given this one:

```sh
cd ../htmseek
bin/rails "htmseek:test:plugin[../htmseek-pubmed]"                      # this plugin's own tests; no database is needed
bin/rails "htmseek:test:source[pubmed,../htmseek-pubmed]"               # HTMseek's tests with this folder and the biomedical plugin as its only real ones, and the above
bin/rubocop --config ../htmseek-pubmed/.rubocop.yml ../htmseek-pubmed   # HTMseek's RuboCop, in its style
```

In the owner's workspace the same three are `asgard test_check`, `asgard set_check` and `asgard rubocop_check`, run in this folder; `HTMSEEK_APP` names the checkout of HTMseek for them, and without it `../htmseek` is taken. They are in `.loki`, which belongs to that workspace and needs its shared task files, so it does nothing elsewhere. There is no Rakefile.

The second needs HTMseek's test database, and the biomedical plugin as HTMseek has it installed. Set the database up once, as HTMseek's README says, with a service name of your own so that no real data is touched:

```sh
cd ../htmseek
export HTMSEEK_SERVICE_NAME=htmseekpubmed
RAILS_ENV=test bin/rails db:test:prepare htmseek:database htmseek:fixture:load
```

The set includes the tests of HTMseek with this plugin installed, which are in `test/installed/`: a saved search from its address to the documents that wait, the adoption, and what HTMseek says when the biomedical plugin is missing. They may name parts of HTMseek that are not public, which this plugin's own tests may not. Each file there begins with a guard: in a run of this plugin's own tests it is one skipped test, which says so, and it asks for no database.

One file by itself:

```sh
cd ../htmseek
bundle exec ruby -Ilib ../htmseek-pubmed/test/feed_test.rb
```

No test asks the network: WebMock answers for PubMed. The feeds and records in the tests are made up; nothing here was recorded from PubMed or from anybody's searches.

CI checks HTMseek out at `develop` beside this repository and runs the same three commands, the second without HTMseek's tests in a browser (`HTMSEEK_BROWSER_TESTS=no`): they test nothing of this plugin, and a runner without a graphics card is slow to draw the Graph tab. It runs for every pull request and every push to `main`, once a week, and when it is started by hand, then against any branch of HTMseek (`htmseek_ref`).

## Changing it

HTMseek's `Gemfile.lock` names one revision of this gem; `main` may be ahead of it. A change that needs a change of HTMseek too is proved by starting CI by hand against HTMseek's branch, and is merged here first. HTMseek's manual says how, under *Writing a plugin > The gem*.

Raise `Htmseek::Pubmed::VERSION` when a change lets the plugin read what it refused before: only another version number makes the sources ask for that again. A new revision with the same number does not.

## Releasing

A release is `asgard release` in the owner's workspace, on `main`: every quality gate, the package in `pkg/`, the tag `v<version>`, and the push to rubygems.org. `htmseek-biomedical` is released before it, as this gem depends on it.
HTMseek's manual has the whole procedure and what HTMseek's `Gemfile` does afterwards, under *Writing a plugin > The gem*.

## Licence

MIT, see [LICENSE](LICENSE).
