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
      # Another collection is where this one should be. The message says what to do.
      class Refused < StandardError
        # @param wanted [String] the namespace that the articles are in
        # @param name [String] and slug: and namespace: of the other collection
        def initialize(wanted, name:, slug:, namespace:)
          super(<<~WORDS)
            Nothing was taken over. The collection "#{name}" (/c/#{slug}) was made by hand, in the namespace #{namespace}, and the articles from before are in #{wanted}.
            Give it another name and address, then do this again:
            bin/rails runner 'Collection.first(slug: "#{slug}").update(name: "#{name} 2", slug: "#{::Collection.free_slug(slug)}")'
          WORDS
        end
      end

      # What was done
      #
      # counts  - Hash of what was made anew: sources, documents, listings, readings
      # shared  - Array of [key of the article, memory, its new number] whose memory another article has too
      # missing - Array of keys whose memory is gone: they wait to be imported again
      # repaired - Hash of what an earlier version had left otherwise: name of an enricher or "stamps" => how many documents
      Report = Data.define(:counts, :shared, :missing, :repaired) do
        # @return [String]
        def to_s
          [ "New: #{counts.map { |what, count| "#{count} #{what}" }.join(", ")}.",
            *("Repaired: #{repaired.map { |what, count| "#{what} of #{count} documents" }.join(", ")}." if repaired.any?),
            *shared.map { |key, node, id| "PMID #{key} has the same text as another article, and shares its memory #{node}. Its document is number #{id}." },
            *missing.map { "PMID #{it} has no memory any more, and waits to be imported again." } ].join("\n")
        end
      end

      # @param old [#call] gives the rows of one of OldTables::NAMES, each a Hash with String keys, by id
      # @param collection [Hash] see COLLECTION
      def initialize(old, collection: COLLECTION)
        @old        = old
        @wanted     = collection
        @articles   = old.call(:articles).map { Article.new(it) }
        @collection = nil
      end

      # @return [Report]
      # @raise [Refused] then nothing was done
      def call
        HTM.db.transaction do
          HTM::NodeMerge.lock # before any document, as everywhere
          @collection = place
          sources     = adopt_sources
          known       = known_documents
          given       = documents(known.keys)
          counts      = { sources: sources.count(&:last), documents: given.size, listings: adopt_listings(sources), readings: adopt_readings(sources) }
          repaired    = repair(known)
          @collection.changed! if [ *counts.values, *repaired.values ].any?(&:positive?)
          Report.new(counts:, repaired:, shared: given.filter_map(&:shared), missing: given.filter_map(&:missing))
        end
      end

      private

      # The collection is known by its namespace, where the memories are; its name
      # may have been changed since. One that was made by hand has another
      # namespace: none of the memories would be found, and all be read again.
      #
      # @return [::Collection]
      def place
        slug, name, namespace = @wanted.values_at(:slug, :name, :namespace)
        ::Collection.first(namespace:) || begin
          other = ::Collection.where(slug:).or(Sequel.function(:lower, :name) => name.downcase).first
          raise Refused.new(namespace, **other.values.slice(:name, :slug, :namespace)) if other

          ::Collection.create(**@wanted)
        end
      end

      # A source is known by its place, as its name may have been changed since; or
      # by its name, when the place was
      #
      # @return [Array<Array(Integer, ::Source, Boolean)>] the feed's number, its source, and whether that is new
      def adopt_sources
        by_name  = @collection.sources_dataset.as_hash(:name)
        by_place = by_name.values.to_h { [ Source.place(it.where), it ] }
        @old.call(:feeds).map do |row|
          source = by_place[Source.place(row["url"])] || by_name[row["name"]]
          [ row["id"], source || adopt_source(row), source.nil? ]
        end
      end

      def adopt_source(row) = ::Source.create(collection_id: @collection.id, **Rows.source(row))

      # @return [Hash{String => ::Document}] by the key of the article, those that are here already
      def known_documents = @collection.documents_dataset.where(kind: "pubmed", key: @articles.map(&:pmid)).as_hash(:key)

      # @param known [Hash{String => ::Document}]
      # @return [Hash{String => Integer}] see Report
      def repair(known)
        old   = @articles.select { known.key?(it.pmid) }
        nodes = nodes_of(old)
        moved = @collection.within do
          old.flat_map { |article| Repair.new(known[article.pmid], Adopted.new(article, nodes[article.node_id], @collection).gifts).call }
        end
        { **moved.tally, "stamps" => stamp(old, known) }.select { |_, count| count.positive? }
      end

      # Without a stamp, every article would be taken for changed by the next reading
      #
      # @return [Integer] how many documents had none
      def stamp(articles, known)
        bare = ::Listing.where(stamp: nil, source_id: @collection.sources_dataset.select(:id))
        articles.count { |article| bare.where(document_id: known[article.pmid].id).update(stamp: article.stamp).positive? }
      end

      # @param known [Array<String>] keys
      # @return [Array<Adopted>] the documents that are new
      def documents(known)
        fresh = @articles.reject { known.include?(it.pmid) }
        nodes = nodes_of(fresh)
        store(fresh.map { Adopted.new(it, nodes[it.node_id], @collection) })
      end

      # Each gets the number of its memory, unless another document has that
      #
      # @param adopted [Array<Adopted>]
      # @return [Array<Adopted>] the same
      def store(adopted)
        taken = ::Document.select_map(:id).to_set
        first, others = adopted.partition { (id = it.memory) && taken.add?(id) }
        first.each { |one| one.store(id: one.memory) }
        count_on
        others.each(&:store)
        first + others
      end

      # @return [Hash{Integer => Hash}] the memories that are still there
      def nodes_of(articles)
        nodes = HTM.db[:nodes].where(id: articles.filter_map(&:node_id), namespace: @collection.namespace).select(:id, :metadata).as_hash(:id)
        headings(nodes.keys).each { |id, terms| nodes[id][:headings] = terms }
        nodes
      end

      # @param node_ids [Array<Integer>] of the collection
      # @return [Hash{Integer => Array<Hash>}] the MeSH headings that they are tagged with
      def headings(node_ids)
        mesh = MESH.name
        rows = @collection.within do
          HTM::Models::NodeTag.where(node_id: node_ids).join(:tags, id: :tag_id).join(:vocabulary_terms, id: :vocabulary_term_id)
                              .where(vocabulary: mesh).order(:node_id, :external_id)
                              .select_map([ :node_id, Sequel[:external_id].as(:code), Sequel[:label].as(:name) ])
        end
        rows.each_with_object({}) { |(id, code, name), found| (found[id] ||= []) << { "vocabulary" => mesh, "code" => code, "name" => name } }
      end

      # The next new number is above all that were given so far
      def count_on
        HTM.db.get(Sequel.lit("setval('htmseek_documents_id_seq', greatest((SELECT max(id) FROM htmseek_documents), nextval('htmseek_documents_id_seq')))"))
      end

      # @return [Integer] how many are new
      def adopt_listings(sources)
        old  = @articles.to_h { [ it.id, it ] }
        ids  = @collection.documents_dataset.select_hash(:key, :id)
        mine = sources.to_h { |feed_id, source, _| [ feed_id, source.id ] }
        rows = @old.call(:feed_articles).map do |row|
          at      = Article.time(row["created_at"])
          article = old.fetch(row["article_id"])
          { source_id: mine.fetch(row["feed_id"]), document_id: ids.fetch(article.pmid), stamp: article.stamp, last_seen_at: at, created_at: at }
        end
        insert_new(::Listing, rows, %i[source_id document_id])
      end

      # @return [Integer] how many are new
      def adopt_readings(sources)
        mine = sources.to_h { |feed_id, source, _| [ feed_id, source ] }
        rows = @old.call(:feed_runs).map { |row| Rows.reading(row, mine.fetch(row["feed_id"]).id) }
        made = insert_new(::Reading, rows, %i[source_id created_at])
        mine.each_value { |source| source.update(last_read_at: source.readings_dataset.max(:finished_at)) } if made.positive?
        made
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
require_relative "repair"
require_relative "rows"
require_relative "old_tables"
