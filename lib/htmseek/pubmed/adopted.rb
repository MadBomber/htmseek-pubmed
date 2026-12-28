# frozen_string_literal: true

require "json"

module Htmseek
  module Pubmed
    class Adoption
      # A row of the old table of articles
      class Article
        # @param text [String, Time, nil] SQLite keeps times as texts, in UTC
        # @return [Time, nil]
        def self.time(text)
          return text unless text.is_a?(String)

          Time.new("#{text[0, 19].tr("T", " ")} UTC", in: "UTC") + "0#{text[/\.\d+/]}".to_r
        end

        # @param value [Object] as SQLite may have it
        def self.true?(value) = [ true, 1, "1", "t" ].include?(value)

        # @param row [Hash]
        def initialize(row) = @row = row

        def id      = @row["id"]
        def pmid    = @row["pmid"]
        def node_id = @row["node_id"]
        def title   = @row["title"]
        def date    = @row["published_on"]&.then { Date.parse(it.to_s) }

        # @return [String] what follows the title; the title when nothing does
        def text = @row["content"].delete_prefix(title).strip.then { it.empty? ? title : it }

        # @return [Hash]
        def metadata = @metadata ||= @row["metadata"].then { it.is_a?(String) ? JSON.parse(it) : it.to_h }

        # @return [Hash{Symbol => Time, nil}]
        def times = %i[started_at imported_at created_at].to_h { [ it, self.class.time(@row[it.to_s]) ] }

        # @param there [Boolean] whether its memory is
        # @return [Hash] of the columns that say how far it is
        def progress(there)
          state = @row["state"]
          state = "waiting" unless state == "failed" || (state == "imported" && there)
          { state:, attempts: @row["attempts"], error: @row["error"] }
        end
      end

      # An article on its way into the tables of the documents
      class Adopted
        FACETS = %w[pmid journal doi pmcid].freeze

        attr_reader :article, :node

        # @param article [Article]
        # @param node [Hash, nil] its memory: id and metadata
        # @param collection [::Collection]
        def initialize(article, node, collection)
          @article    = article
          @node       = node
          @collection = collection
          @document   = nil
        end

        # @param id [Hash] id: the number it gets; without it, the next one
        # @return [void]
        def store(**id)
          @document = ::Document.dataset.returning.insert(**row, **id).first
          version   = ::Version.dataset.insert(document_id: @document[:id], number: 1, current: !node.nil?, text: article.text, digest: ::Version.digest(article.text),
                                               fetched_at: article.times[:created_at])
          return unless node

          ::Piece.dataset.insert(version_id: version, node_id: node[:id], position: 0)
          mark unless shared
        end

        # @return [Array, nil] see Report
        def shared = ([ article.pmid, node[:id], @document[:id] ] if node && node[:id] != @document[:id])

        # @return [String, nil] see Report
        def missing = (article.pmid if article.node_id && node.nil?)

        # @return [Hash] of the table of documents
        def row
          metadata = article.metadata
          { collection_id: @collection.id, kind: "pubmed", key: article.pmid, title: article.title, address: metadata["url"], date: article.date,
            facets: Sequel.pg_jsonb({ "pmid" => article.pmid, **metadata.slice(*FACETS) }), details: Sequel.pg_jsonb(details), **article.progress(!node.nil?), **article.times }
        end

        # Where the authors work is known to the memory only: it was asked for later
        #
        # @return [Hash]
        def details
          places = @node.to_h[:metadata].to_h["affiliations"]
          people = article.metadata["authors"].to_a.map { { "name" => it, "places" => places.to_h[it].to_a } }
          people.empty? ? {} : { "people" => people }
        end

        private

        # The core's own keys beside what the memory has
        def mark
          keys = { "document_id" => @document[:id], "piece" => 0, "kind" => "pubmed" }
          HTM.db[:nodes].where(id: node[:id]).update(metadata: Sequel.lit("metadata || ?::jsonb", JSON.generate(keys)))
        end
      end
    end
  end
end
