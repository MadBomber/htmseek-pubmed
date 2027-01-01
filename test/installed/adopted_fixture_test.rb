# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"

# The documents of the test memory are kept as files. They are what the adoption
# makes of the same articles, as HTMseek had them before there were collections.
class AdoptedFixtureTest < ActiveSupport::TestCase
  TIMES = %i[id created_at updated_at].freeze
  LATER = %w[enrichment affiliations document_id piece kind].freeze # what was not in the metadata of an article then

  setup { @collection = Collection.first(slug: MemoryFixture::SLUG) }

  # @return [Array<Hash>] the articles, as the old table had them
  def articles
    HTM.db[:nodes].where(namespace: @collection.namespace).order(:id).all.filter_map do |node|
      metadata = node[:metadata].to_h
      next unless metadata["source"] == "pubmed"

      at = node[:created_at].iso8601(6)
      { "id" => node[:id], "node_id" => node[:id], "pmid" => metadata["pmid"], "title" => metadata["title"], "content" => node[:content], "metadata" => metadata.except(*LATER),
        "published_on" => node[:occurred_at].iso8601, "state" => "imported", "attempts" => 1, "imported_at" => at, "created_at" => at }
    end
  end

  # @return [Hash{Symbol => Array<Hash>}] all that is known of the documents, without the numbers and times of the rows
  def known
    ids      = @collection.documents_dataset.select(:id)
    versions = HTM.db[:htmseek_versions].where(document_id: ids)
    { documents: rows(@collection.documents_dataset.naked.order(:id), :collection_id, but: TIMES - [ :id ]),
      versions: rows(versions.order(:document_id), :fetched_at),
      pieces: HTM.db[:htmseek_pieces].join(:htmseek_versions, id: :version_id).where(document_id: ids).order(:node_id).select_map(%i[document_id node_id position]),
      enrichments: rows(HTM.db[:htmseek_enrichments].where(document_id: ids).order(:document_id, :enricher), :done_at) }
  end

  def rows(dataset, *more, but: TIMES) = dataset.all.map { |row| row.except(*but, *more).transform_values { it.respond_to?(:to_hash) ? it.to_hash : it } }

  test "they are what the adoption makes of the old articles" do
    before = known
    old    = articles
    HTM.db[:htmseek_documents].where(collection_id: @collection.id).delete
    report = Htmseek::Pubmed::Adoption.new(->(table) { table == :articles ? old : [] }).call

    assert_equal old.size, report.counts[:documents]
    assert_operator old.size, :>, 40
    before.each { |table, rows| assert_equal rows, known[table], table }
  end
end
