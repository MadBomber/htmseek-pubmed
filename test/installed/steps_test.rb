# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"

# What PubMed's enrichers add is a step beside those of HTM
class PubmedStepsTest < ActiveSupport::TestCase
  setup do
    @collection = make_collection("Brains", domain: "biomedical")
    @source = make_source(kind: "pubmed", where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/")
    article = make_document(1, source: @source, kind: "pubmed", now: :stored)
    Enrichment.create(document_id: article.id, enricher: "headings", state: "done", done_at: Time.current)
  end

  # @return [Array<Array>] the steps of a collection whose names match, each with what is done and what waits
  def steps(collection, names) = Pipeline.new(collection).steps.select { it.name.match?(names) }.map { [ it.name, it.title, it.done, it.waiting ] }

  # The biomedical plugin is there wherever PubMed is: PubMed declares that it needs it
  test "MeSH headings are a step of articles, in a biomedical collection only" do
    assert_equal [ [ "enricher:headings", "MeSH headings", 1, 0 ] ], steps(@collection, /headings/)
    assert_empty steps(make_collection("Books", domain: "general"), /headings|affiliations/)
  end

  # PubMed works without the authors plugin, so it does not declare it: the enricher waits for the extension. Whether
  # the plugin is there is asked of what was loaded, and not of the extension, which is what the step depends on
  test "affiliations are a step of articles where the authors plugin is installed, and none where it is not" do
    expected = Htmseek::Plugins.homes.key?("authors") ? [ [ "enricher:affiliations", "Affiliations", 0, 1 ] ] : []

    assert_equal expected, steps(@collection, /affiliations/)
    assert_equal [ "enricher:headings", *expected.map(&:first) ], steps(@collection, /headings|affiliations/).map(&:first), "the headings first"
  end
end
