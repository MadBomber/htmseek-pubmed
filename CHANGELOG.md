# Changelog

## 0.4.0 - 2027-01-01

- The number follows HTMseek's: a plugin has the first two numbers of the HTMseek it is made for, 0.4, which HTMseek has from the htm gem that it is built on. HTMseek does not start with a plugin of another 0.x. The third number is the plugin's own. There was no 0.1.0 to 0.3.x of this gem.
- The PubMed plugin of HTMseek as a gem of its own. Until now it was the folder `plugins/pubmed` of the application; its history is kept here.
- What it does is unchanged: the articles of a saved PubMed search, read from its RSS feed, with their MeSH headings and the workplaces of their authors from PubMed's records, and the task that takes an installation from before collections over.
- New: NCBI is told which program asks (`tool=htmseek-pubmed`) and, where it is set, the address of its developer. An API key is taken from `NCBI_API_KEY` ([#1](https://github.com/MadBomber/htmseek-pubmed/issues/1)).
- It depends on `htmseek-biomedical`, the plugin that it declares it needs.
- `Htmseek::Pubmed::VERSION`.
- `test/names_test.rb`: the plugin and its tests name nothing of the application that is not public.
- Its own tests need neither Rails nor a database any more. The test of what the application says without the biomedical plugin moved to the application (`test/plugins/installed/pubmed`).
- For those who have the plugin from before: with the new number, each source asks once more, at its next reading, for what it could not take before.
- `docs/manual.md`: what the plugin adds to HTMseek, for those who use it. It is in the package.
- `test/installed/`: the tests of HTMseek with this plugin installed, which were in HTMseek (`test/plugins/installed/pubmed`). They are skipped when the plugin is tested on its own.
