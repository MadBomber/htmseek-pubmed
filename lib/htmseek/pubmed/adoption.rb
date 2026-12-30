# frozen_string_literal: true

require "htmseek/adopting"

module Htmseek
  module Pubmed
    # Takes the articles that HTMseek had before there were collections over into
    # one: its feeds become sources, its articles documents. The memories stay as
    # they are, with the same numbers, so that links and kept answers stay right.
    #
    # It says what there was, and the core writes it down (Htmseek::Adopting).
    # Everything can be done again: what is there is left alone. The old tables
    # are only read.
    class Adoption
      COLLECTION = { slug: "down-syndrome-research", name: "Down syndrome research", domain: "biomedical", public: true,
                     namespace: "default", answers_namespace: "atlas" }.freeze

      # Another collection is where this one should be. The message says what to do.
      Refused = Adopting::Refused

      # What was done, see Htmseek::Adopting::Report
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
        @old      = old
        @wanted   = collection
        @articles = old.call(:articles).map { Article.new(it) }
      end

      # @return [Report]
      # @raise [Refused] then nothing was done
      def call
        done = adopting.call(sources: @old.call(:feeds).map { Rows.source(it) }, documents: @articles.map(&:document),
                             listings: listings, readings: @old.call(:feed_runs).map { Rows.reading(it) })
        Report.new(**done.to_h)
      end

      # @return [Htmseek::Adopting] a source is known by its place however its address is written; what PubMed
      #   was asked for later is what the enrichers gave
      def adopting
        Adopting.new(collection: @wanted, kind: Source.about.name, vocabularies: [ MESH.name ], same_place: Source.method(:place),
                     gifts: Gifts.method(:of), apart: Gifts.method(:apart))
      end

      # @return [Array<Htmseek::Adopting::Listed>] which feed had which article
      def listings
        old = @articles.to_h { [ it.id, it ] }
        @old.call(:feed_articles).map { Rows.listed(it, old.fetch(it["article_id"])) }
      end
    end
  end
end

require_relative "article"
require_relative "gifts"
require_relative "rows"
require_relative "old_tables"
