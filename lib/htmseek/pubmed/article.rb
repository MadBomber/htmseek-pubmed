# frozen_string_literal: true

require "json"

module Htmseek
  module Pubmed
    class Adoption
      # A row of the old table of articles
      class Article
        FACETS = %w[pmid journal doi pmcid].freeze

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
        def times = %i[imported_at created_at].to_h { [ it, self.class.time(@row[it.to_s]) ] }

        # @return [Hash] of the columns that say why it is not in the memory
        def progress = { attempts: @row["attempts"], error: @row["error"], failed_at: (times[:created_at] if @row["state"] == "failed") }

        # @return [Hash] its facets, as the feed brought them
        def facets = { "pmid" => pmid, **metadata.slice(*FACETS) }

        # @return [Hash] who wrote it, by name alone: a feed says no more
        def details
          people = metadata["authors"].to_a.map { { "name" => it, "places" => [] } }
          people.empty? ? {} : { "people" => people }
        end

        # @return [Htmseek::Adopting::Document] all that was known of it, for the core to write down
        def document
          Adopting::Document.new(key: pmid, title:, text:, address: metadata["url"], date:, facets:, details:, memory: node_id, stamp:,
                                 created_at: times[:created_at], imported_at: times[:imported_at], waiting: progress)
        end
      end
    end
  end
end
