# Changelog

## 0.1.0 (not released)

- The PubMed plugin of HTMseek as a gem of its own. Until now it was the folder `plugins/pubmed` of the application; its history is kept here.
- What it does is unchanged: the articles of a saved PubMed search, read from its RSS feed, with their MeSH headings and the workplaces of their authors from PubMed's records, and the task that takes an installation from before collections over.
- It depends on `htmseek-biomedical`, the plugin that it declares it needs.
- `Htmseek::Pubmed::VERSION`.
- `test/names_test.rb`: the plugin and its tests name nothing of the application that is not public.
- Its own tests need neither Rails nor a database any more. The test of what the application says without the biomedical plugin moved to the application (`test/plugins/installed/pubmed`).
- `docs/manual.md`: what the plugin adds to HTMseek, for those who use it. It is in the package.
