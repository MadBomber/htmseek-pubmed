# frozen_string_literal: true

module Htmseek
  module Pubmed
    # Takes the articles that HTMseek had before there were collections over into
    # one: its feeds become sources, its articles documents. The memories stay as
    # they are, with the same numbers, so that links and kept answers stay right.
    #
    # Everything can be done again: what is there is left alone. The old tables
    # are only read.
    class Adoption
      COLLECTION = { slug: "down-syndrome-research", name: "Down syndrome research", domain: "biomedical", public: true,
                     namespace: "default", answers_namespace: "atlas" }.freeze
      TABLES = %i[feeds articles feed_articles feed_runs].freeze

      # What was done
      #
      # counts  - Hash of what was made anew: sources, documents, listings, readings
      # shared  - Array of [key of the article, memory, its new number] whose memory another article has too
      # missing - Array of keys whose memory is gone: they wait to be imported again
      Report = Data.define(:counts, :shared, :missing) do
        # @return [String]
        def to_s
          [ "New: #{counts.map { |what, count| "#{count} #{what}" }.join(", ")}.",
            *shared.map { |key, node, id| "PMID #{key} has the same text as another article, and shares its memory #{node}. Its document is number #{id}." },
            *missing.map { "PMID #{it} has no memory any more, and waits to be imported again." } ].join("\n")
        end
      end

      # @param old [#call] gives the rows of one of TABLES, each a Hash with String keys, by id
      # @param collection [Hash] see COLLECTION
      def initialize(old, collection: COLLECTION)
        @old        = old
        @wanted     = collection
        @articles   = old.call(:articles).map { Article.new(it) }
        @collection = nil
      end

      # @return [Report]
      def call
        HTM.db.transaction do
          @collection = ::Collection.first(slug: @wanted[:slug]) || ::Collection.create(**@wanted)
          sources     = adopt_sources
          given       = documents
          counts      = { sources: sources.count(&:last), documents: given.size, listings: adopt_listings(sources), readings: adopt_readings(sources) }
          @collection.changed! if counts.values.any?(&:positive?)
          Report.new(counts:, shared: given.filter_map(&:shared), missing: given.filter_map(&:missing))
        end
      end

      private

      # @return [Array<Array(Integer, ::Source, Boolean)>] the feed's number, its source, and whether that is new
      def adopt_sources
        known = @collection.sources_dataset.as_hash(:name)
        @old.call(:feeds).map do |row|
          source = known[row["name"]]
          [ row["id"], source || adopt_source(row), source.nil? ]
        end
      end

      def adopt_source(row)
        ::Source.create(collection_id: @collection.id, kind: "pubmed", name: row["name"], where: row["url"], every_hours: row["interval_hours"],
                        overrides: { "limit" => row["article_limit"] }, paused: Article.true?(row["paused"]), next_read_at: Article.time(row["next_check_at"]))
      end

      # @return [Array<Adopted>] the documents that are new
      def documents
        known  = @collection.documents_dataset.select_map(:key)
        fresh  = @articles.reject { known.include?(it.pmid) }
        nodes  = nodes_of(fresh)
        taken  = ::Document.select_map(:id).to_set
        first, others = fresh.map { Adopted.new(it, nodes[it.node_id], @collection) }.partition { |one| one.node && taken.add?(one.article.node_id) }
        first.each { it.store(id: it.article.node_id) }
        count_on
        others.each(&:store)
        first + others
      end

      # @return [Hash{Integer => Hash}] the memories that are still there
      def nodes_of(articles)
        HTM.db[:nodes].where(id: articles.filter_map(&:node_id), namespace: @collection.namespace).select(:id, :metadata).as_hash(:id)
      end

      # The next new number is above all that were given so far
      def count_on
        HTM.db.get(Sequel.lit("setval('htmseek_documents_id_seq', greatest((SELECT max(id) FROM htmseek_documents), nextval('htmseek_documents_id_seq')))"))
      end

      # @return [Integer] how many are new
      def adopt_listings(sources)
        keys = @articles.to_h { [ it.id, it.pmid ] }
        ids  = @collection.documents_dataset.select_hash(:key, :id)
        mine = sources.to_h { |feed_id, source, _| [ feed_id, source.id ] }
        rows = @old.call(:feed_articles).map do |row|
          at = Article.time(row["created_at"])
          { source_id: mine.fetch(row["feed_id"]), document_id: ids.fetch(keys.fetch(row["article_id"])), last_seen_at: at, created_at: at }
        end
        insert_new(::Listing, rows, %i[source_id document_id])
      end

      # @return [Integer] how many are new
      def adopt_readings(sources)
        mine = sources.to_h { |feed_id, source, _| [ feed_id, source ] }
        rows = @old.call(:feed_runs).map { |row| reading(row, mine.fetch(row["feed_id"]).id) }
        made = insert_new(::Reading, rows, %i[source_id created_at])
        mine.each_value { |source| source.update(last_read_at: source.readings_dataset.max(:finished_at)) } if made.positive?
        made
      end

      # One that was going on is over: nobody reads it any more
      def reading(row, source_id)
        over = %w[finished failed].include?(row["state"])
        { source_id:, trigger: row["trigger"], state: over ? row["state"] : "failed", found: row["found"], added: row["added"], left_over: row["left_over"],
          error: over ? row["error"] : "Interrupted by a restart", finished_at: Article.time(row["finished_at"]), created_at: Article.time(row["created_at"]) }
      end

      # @param unique [Array<Symbol>] the columns that say which row it is
      # @return [Integer] how many were not there
      def insert_new(model, rows, unique)
        known = model.where(source_id: rows.map { it[:source_id] }.uniq).select_map(unique).to_set
        fresh = rows.reject { known.include?(it.values_at(*unique)) }
        model.multi_insert(fresh)
        fresh.size
      end
    end
  end
end

require_relative "adopted"
