# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"
require "htmseek/http/made_up"

# A saved search as a source of a collection: from its address to the documents that wait
class PubmedReadingTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @collection = make_collection
    @source     = Source.create(collection_id: @collection.id, name: "Naps", every_hours: 24, **place("abc/?limit=100"))
  end

  def place(rest) = { kind: "pubmed", where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/#{rest}" }

  def problems(**given) = Source.new(collection_id: @collection.id, name: "again", every_hours: 24, **given).tap(&:valid?).errors.full_messages

  test "the same search is one source of a collection, whatever follows it" do
    assert_equal [ "RSS link from PubMed belongs to a source that is already here" ], problems(**place("abc/?limit=5&fc=9"))
    assert_empty problems(**place("def/"))
  end

  test "another address is explained, on the page too" do
    assert_match(/\ARSS link from PubMed must be a PubMed search feed/, problems(kind: "pubmed", where: "https://evil.example/").sole)
    sign_in
    get new_collection_source_path(@collection, kind: "pubmed")
    assert_select "label", "RSS link from PubMed"
    post collection_sources_path(@collection), params: { source: { kind: "pubmed", name: "x", where: "https://example.org/rss", every_hours: 24 } }
    assert_select ".errors li", /must be a PubMed search feed/
  end

  test "its feed is read and its articles queued" do
    stub_request(:get, @source.where).to_return(body: feed_xml(1, 2))
    reading = @source.check
    perform_enqueued_jobs(only: ReadSourceJob)
    assert_equal [ "finished", 2 ], reading.refresh.then { [ it.state, it.added ] }
    assert_enqueued_with(job: ImportNextDocumentJob)
  end

  test "a feed that cannot be read says so" do
    [ { status: 500 }, { status: 404 }, { status: 429 }, { body: "<html><p>no" }, { status: 302, headers: { "Location" => "https://example.org/" } } ].each do |answer|
      stub_request(:get, @source.where).to_return(**answer)
      reading = @source.check
      perform_enqueued_jobs(only: ReadSourceJob)
      assert_predicate reading.refresh, :failed?
      assert_match "PubMed could not be read", reading.error
    end
  end

  test "its texts are abstracts from PubMed only where no other source is" do
    words = -> { get(collection_path(@collection)) && JSON.parse(css_select("script#htmseek").first.text)["wording"].values_at("text", "corpus") }
    assert_equal %w[abstract PubMed], words.call
    Source.create(collection_id: @collection.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24)
    assert_equal [ "document", nil ], words.call
  end
end
