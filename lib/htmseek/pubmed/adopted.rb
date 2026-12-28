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

        # @return [String] the stamp of the article in its feed, while that has not changed
        def stamp
          journal, authors, doi, pmcid = metadata.values_at("journal", "authors", "doi", "pmcid")
          abstract = text == title ? "" : text
          Source.stamp(Feed::Article.new(pmid:, title:, abstract:, journal:, date: @row["published_on"]&.to_s, authors: authors.to_a, doi:, pmcid:))
        end

        # @return [Hash{Symbol => Time, nil}]
        def times = %i[started_at imported_at created_at].to_h { [ it, self.class.time(@row[it.to_s]) ] }

        # @return [Hash] of the columns that say how far it is, when its memory is there
        def progress
          state = @row["state"]
          { state: %w[imported failed].include?(state) ? state : "waiting", attempts: @row["attempts"], error: @row["error"] }
        end
      end

      # An article on its way into the tables of the documents
      class Adopted
        FACETS = %w[pmid journal doi pmcid].freeze

        attr_reader :article, :node

        # @param article [Article]
        # @param node [Hash, nil] its memory: id, metadata and, if it has any, headings: Array of the terms it is tagged with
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
          text      = article.text
          store_gifts
          version   = ::Version.dataset.insert(document_id: @document[:id], number: 1, current: !node.nil?, text:, digest: ::Version.digest(text), fetched_at: article.times[:created_at])
          return unless node

          ::Piece.dataset.insert(version_id: version, node_id: node[:id], position: 0)
          mark unless shared
        end

        # @return [Integer, nil] the number of its memory
        def memory = node.to_h[:id]

        # @return [Array, nil] see Report
        def shared
          number = @document[:id]
          [ article.pmid, memory, number ] if memory && memory != number
        end

        # @return [String, nil] see Report
        def missing = (article.pmid if article.node_id && node.nil?)

        # @return [Hash] of the table of documents
        def row
          pmid, metadata = article.pmid, article.metadata
          { collection_id: @collection.id, kind: "pubmed", key: pmid, title: article.title, address: metadata["url"], date: article.date,
            **filled, **progress, **article.times }
        end

        # @return [Hash] one that has lost its memory waits for a new one
        def progress = article.progress.then { |now| node || now[:state] == "failed" ? now : now.merge(state: "waiting") }

        # @return [Hash] "facets" and "details", as the feed brought them
        def own
          metadata = article.metadata
          people   = metadata["authors"].to_a.map { { "name" => it, "places" => [] } }
          { "facets" => { "pmid" => article.pmid, **metadata.slice(*FACETS) }, "details" => people.empty? ? {} : { "people" => people } }
        end

        # What PubMed was asked for later is known to the memory only
        #
        # @return [Hash{String => Hash}] name of an enricher => what it would have given
        def gifts
          metadata, terms = node.to_h.values_at(:metadata, :headings)
          people = metadata.to_h["affiliations"]&.map { |name, own| { "name" => name, "places" => own.to_a } }
          { Affiliations => people && { "people" => people }, Headings => terms && { "terms" => terms } }.compact.transform_keys { it.about.name }
        end

        # @return [Hash{Symbol => Object}] of the columns with what is said beside the text
        def filled
          all = gifts.values.reduce(own) { |sum, gave| Enriching::Gift.add(sum, gave) }
          { **all.transform_keys(&:to_sym), brought: (own if gifts.any?) }.transform_values { it && Sequel.pg_jsonb(it) }
        end

        private

        # So that PubMed is not asked for them again
        def store_gifts
          gifts.each { |enricher, gave| ::Enrichment.dataset.insert(document_id: @document[:id], enricher:, state: "done", gave: Sequel.pg_jsonb(gave), done_at: article.times[:imported_at]) }
        end

        # The core's own keys beside what the memory has
        def mark
          keys = { "document_id" => @document[:id], "piece" => 0, "kind" => "pubmed" }
          HTM.db[:nodes].where(id: node[:id]).update(metadata: Sequel.lit("metadata || ?::jsonb", JSON.generate(keys)))
        end
      end
    end
  end
end
