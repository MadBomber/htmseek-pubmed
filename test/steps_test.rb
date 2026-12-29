require "test_helper"

# What PubMed's enrichers add is a step beside those of HTM
class PubmedStepsTest < ActiveSupport::TestCase
  test "MeSH headings and affiliations are steps of articles, in a biomedical collection only" do
    skip "the biomedical plugin is not installed, and the MeSH headings are a step of its domain only" unless Htmseek.registry.domain("biomedical")

    @collection = make_collection("Brains", domain: "biomedical")
    @source = make_source(kind: "pubmed", where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/")
    article = make_document(1, source: @source, kind: "pubmed", now: :stored)
    Enrichment.create(document_id: article.id, enricher: "headings", state: "done", done_at: Time.current)
    steps = Pipeline.new(@collection).steps.select { it.name.match?(/headings|affiliations/) }

    assert_equal [ [ "enricher:headings", "MeSH headings", 1, 0 ], [ "enricher:affiliations", "Affiliations", 0, 1 ] ], steps.map { [ it.name, it.title, it.done, it.waiting ] }
    assert_empty Pipeline.new(make_collection("Books", domain: "general")).steps.map(&:name) & steps.map(&:name)
  end
end
