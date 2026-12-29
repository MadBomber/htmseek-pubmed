require "test_helper"
require "support/whole_lists"

# What HTMseek had before there were collections, taken over into one
class PubmedAdoptionTest < ActiveSupport::TestCase
  include WholeLists

  # The domain is the core's own: what is taken over does not depend on which one it is, and PubMed is tested without the biomedical plugin too
  COLLECTION = { slug: "old-ones", name: "Old ones", domain: "general", public: true, namespace: "adoption-test", answers_namespace: "adoption-answers" }.freeze
  AT         = "2026-12-01 10:00:00.250000".freeze

  setup do
    @node = HTM.db[:nodes].insert(namespace: "adoption-test", content: "Knee\n\nIt bends.", content_hash: "k" * 64,
                                  metadata: Sequel.pg_jsonb({ "source" => "pubmed", "pmid" => "11", "affiliations" => { "Ann Lee" => [ "Boston" ] } }))
    @old  = { feeds: [ { "id" => 7, "url" => "https://pubmed.ncbi.nlm.nih.gov/rss/search/tok/?limit=100", "name" => "Knees", "interval_hours" => 24, "article_limit" => 5, "paused" => 1,
                         "next_check_at" => AT } ],
              articles: [ article(1, "11", @node), article(2, "12", @node), article(3, "13", 999_999_999), article(4, "14", nil, state: "importing"), article(5, "15", nil, state: "failed", error: "why", attempts: 3) ],
              feed_articles: [ 1, 2, 3 ].map { { "feed_id" => 7, "article_id" => it, "created_at" => AT } },
              feed_runs: [ reading("finished", AT), reading("running", "2026-12-02 10:00:00") ] }
  end

  def article(id, pmid, node_id, state: "imported", **more)
    { "id" => id, "pmid" => pmid, "node_id" => node_id, "title" => "Knee", "content" => "Knee\n\nIt bends.", "published_on" => "2026-11-30", "state" => state, "attempts" => 1, "error" => nil,
      "metadata" => JSON.generate("url" => "https://pubmed.ncbi.nlm.nih.gov/#{pmid}/", "journal" => "J", "authors" => [ "Ann Lee" ], "pmid" => pmid),
      "started_at" => AT, "imported_at" => AT, "created_at" => AT, **more.transform_keys(&:to_s) }
  end

  def reading(state, at) = { "feed_id" => 7, "trigger" => "schedule", "state" => state, "found" => 3, "added" => 2, "left_over" => 0, "error" => nil, "created_at" => at, "finished_at" => (at if state == "finished") }

  def adopt    = Htmseek::Pubmed::Adoption.new(->(table) { @old.fetch(table) }, collection: COLLECTION).call
  def documents = Collection.first(slug: "old-ones").documents_dataset.as_hash(:key)

  test "a document has the number of its memory, and all that was known of the article" do
    adopt
    knee = documents["11"]
    assert_equal [ @node, [ @node ], true, "It bends.", "J" ], [ knee.id, knee.node_ids, knee.stored?, knee.versions.first.text, knee.facets["journal"] ]
    assert_equal [ { "name" => "Ann Lee", "places" => [ "Boston" ] } ], knee.people.map(&:to_h)
    assert_equal({ "document_id" => @node, "piece" => 0, "kind" => "pubmed" }, HTM.db[:nodes].where(id: @node).get(:metadata).to_h.slice("document_id", "piece", "kind"))
    assert_equal Time.utc(2026, 12, 1, 10, 0, 0.25r), knee.imported_at.utc
  end

  # The first two share a memory; see "of two articles with one memory"
  test "what was taken over is found by its year and by its source" do
    adopt
    collection = Collection.first(slug: "old-ones")
    source     = collection.sources.first
    queries    = [ "", "q=bends", "y=2026", "f=facet.source.#{source.id}", "f=facet.journal.J" ]

    assert_equal [ [ 1, [ @node ] ] ] * queries.size, queries.map { total_and_listed(collection.refresh, it) }
    assert_equal ({ 2_026 => 1 }), Htmseek::ResultSet.new(Htmseek::Query.new, collection).counts.years.now
    assert_equal [ 1, false ], collection.values.values_at(:revision, :untold), "a change is told once"
  end

  test "what PubMed was asked for later is what the enrichers gave, so it is not asked again" do
    term = HTM.db[:vocabulary_terms].insert(vocabulary: "mesh", external_id: "D9999", label: "Knees", path: "mesh:knees-test", names: Sequel.pg_array([ "knees" ], :text))
    tag  = HTM.db[:tags].insert(name: "mesh:knees-test", vocabulary_term_id: term)
    HTM.db[:node_tags].insert(node_id: @node, tag_id: tag)
    adopt
    knee = documents["11"]
    assert_equal %w[affiliations headings], knee.enrichments_dataset.done.select_order_map(:enricher)
    assert_equal [ { "vocabulary" => "mesh", "code" => "D9999", "name" => "Knees" } ], knee.terms.map(&:to_h)
    assert_equal [ [] ], knee.own["details"]["people"].map { it["places"] }
    assert_empty documents["13"].enrichments
  end

  test "of two articles with one memory the first keeps its number, the other gets a new one and shares it" do
    report = adopt
    other  = documents["12"]
    assert_operator other.id, :>, @node
    assert_equal [ @node ], other.node_ids
    assert_equal [ [ "12", @node, other.id ] ], report.shared
    assert_match "PMID 12 has the same text as another article", report.to_s
  end

  test "an article whose memory is gone waits, and so does one that was being read; a failed one stays so" do
    report = adopt
    assert_equal %w[waiting waiting failed], documents.values_at("13", "14", "15").map { state_of(it) }
    assert_equal [ %w[13], [] ], [ report.missing, documents["13"].node_ids ]
    assert_match "PMID 13 has no memory any more", report.to_s
  end

  test "the relations of what was embedded before were looked for" do
    HTM.db[:nodes].where(id: @node).update(embedding: "{1:1}/2000")
    adopt
    assert_equal 0, Pipeline.new(Collection.first(slug: "old-ones")).steps.find { it.name == "embedding" }.waiting
    assert_equal [ @node ], Htmseek::Memory::Relations.found.where(node_id: @node).select_map(:node_id)
  end

  test "a feed is a source with its articles and its history" do
    adopt
    source = Collection.first(slug: "old-ones").sources.first
    assert_equal [ "Knees", 5, true, 24 ], [ source.name, source.limit, source.paused?, source.every_hours ]
    assert_equal %w[11 12 13], source.documents_dataset.select_order_map(:key)
    assert_equal %w[finished failed], source.readings_dataset.order(:created_at).select_map(:state)
  end

  # As step 2.2 took them over: the workplaces among what the feed brought, no
  # word of an enricher, and no stamp
  def as_it_was_left_before
    documents.each_value do |document|
      Enrichment.where(document_id: document.id).delete
      HTM.db[:htmseek_documents].where(id: document.id).update(brought: nil)
      Listing.where(document_id: document.id).update(stamp: nil)
    end
  end

  # The article as the feed has had it all along
  def read_unchanged_feed(pmid = "11")
    article = Htmseek::Pubmed::Feed::Article.new(pmid:, title: "Knee", abstract: "It bends.", journal: "J", date: "2026-11-30", authors: [ "Ann Lee" ], doi: nil, pmcid: nil)
    entry   = Htmseek::Entry.new(key: pmid, stamp: Htmseek::Pubmed::Source.stamp(article), document: article.document)
    Collection.first(slug: "old-ones").sources.first.add_reading({}).take(Htmseek::Listing.new(entries: [ entry ], complete: false))
  end

  def workplaces = documents["11"].people.map { it["places"] }

  test "what an earlier version left is repaired, and the next reading takes no workplace away" do
    adopt
    as_it_was_left_before
    report = adopt

    assert_equal({ "affiliations" => 2, "stamps" => 3 }, report.repaired)
    assert_match "Repaired: affiliations of 2 documents, stamps of 3 documents.", report.to_s
    assert_equal [ [], [ [ "Boston" ] ] ], [ documents["11"].own["details"]["people"].flat_map { it["places"] }, workplaces ]
    assert_equal %w[affiliations], documents["11"].enrichments_dataset.done.select_map(:enricher)

    assert_equal [ 0, 1 ], read_unchanged_feed.then { [ it.changed, it.present ] }
    assert_equal [ [ [ "Boston" ] ], 1, true ], [ workplaces, documents["11"].versions.size, documents["11"].stored? ]
    before = everything
    assert_empty adopt.repaired
    assert_equal before, everything
  end

  test "an article that was read before the repair gets its workplaces back" do
    adopt
    as_it_was_left_before
    read_unchanged_feed
    assert_equal [ [] ], workplaces
    adopt
    assert_equal [ [ "Boston" ] ], workplaces
    read_unchanged_feed
    assert_equal [ [ [ "Boston" ] ], 1 ], [ workplaces, documents["11"].versions.size ]
  end

  test "workplaces that the memory does not have any more are taken from the document" do
    adopt
    as_it_was_left_before
    HTM.db[:nodes].where(id: @node).update(metadata: Sequel.lit("metadata - 'affiliations'"))
    adopt
    read_unchanged_feed
    assert_equal [ [ "Boston" ] ], workplaces
  end

  test "a second time changes nothing" do
    adopt
    before = everything
    assert_equal({ sources: 0, documents: 0, listings: 0, readings: 0 }, adopt.counts)
    assert_equal before, everything
  end

  test "a second time after the collection and the source were given other names changes nothing either" do
    adopt
    collection = Collection.first(slug: "old-ones")
    collection.update(name: "Joints")
    collection.sources.first.update(name: "Hips")
    before = everything
    assert_equal({ sources: 0, documents: 0, listings: 0, readings: 0 }, adopt.counts)
    assert_equal before, everything
  end

  test "a source that reads another place now is still that of its feed" do
    adopt
    Collection.first(slug: "old-ones").sources.first.update(where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/other/?limit=100")
    assert_equal 0, adopt.counts[:sources]
  end

  test "a collection of that name that was made by hand is left alone, and it says what to do" do
    mine = make_collection("Old ones")
    error = assert_raises(Htmseek::Pubmed::Adoption::Refused) { adopt }
    assert_equal [ "old-ones", 0 ], [ mine.slug, mine.documents_dataset.count ]
    assert_match "made by hand, in the namespace htmseek/old-ones", error.message

    eval error.message[/runner '(.*)'/, 1], binding, __FILE__, __LINE__ # rubocop:disable Security/Eval -- what the message tells one to do
    assert_equal 5, adopt.counts[:documents]
  end

  test "a new document gets a number that no memory's document has" do
    adopt
    fresh = Document.create(collection_id: Collection.first(slug: "old-ones").id, kind: "pubmed", key: "99", title: "New")
    assert_operator fresh.id, :>, documents.values.map(&:id).max - 1
  end

  test "the old tables are read from their file, times as UTC, and one that is not there is empty" do
    Dir.mktmpdir do |folder|
      file = File.join(folder, "old.sqlite3")
      Sequel.sqlite(file) do |db|
        db.create_table(:feeds) { primary_key :id; String :name; DateTime :created_at }
        db[:feeds].multi_insert([ { id: 2, name: "b", created_at: nil }, { id: 1, name: "a", created_at: Sequel.lit("'2026-12-01 10:00:00'") } ])
      end
      old = Htmseek::Pubmed::OldTables.new(file)
      assert_equal %w[a b], old.call(:feeds).map { it["name"] }
      assert_equal Time.utc(2026, 12, 1, 10), old.call(:feeds).first["created_at"]
      assert_empty old.call(:articles)
    end
  end

  test "pages from before become those of the collection, once" do
    Dir.mktmpdir do |folder|
      File.write(File.join(folder, "20260101-120000-abcdef.json"), "{}")
      assert_equal [ 1, 0 ], Array.new(2) { Htmseek::Pubmed::OldPages.move_into("old-ones", folder:) }
      assert_path_exists File.join(folder, "old-ones", "20260101-120000-abcdef.json")
    end
  end

  private
    def everything = %i[htmseek_collections htmseek_sources htmseek_documents htmseek_enrichments htmseek_versions htmseek_pieces htmseek_listings htmseek_readings nodes].to_h { [ it, HTM.db[it].order(:id).all ] }
end
