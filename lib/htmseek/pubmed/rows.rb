# frozen_string_literal: true

module Htmseek
  module Pubmed
    class Adoption
      # Rows of the old tables of feeds and readings, as the core takes them over
      module Rows
        module_function

        # @param row [Hash] of the feeds
        # @return [Htmseek::Adopting::Source]
        def source(row)
          Adopting::Source.new(ref: row["id"], name: row["name"], where: row["url"], every_hours: row["interval_hours"], overrides: { "limit" => row["article_limit"] },
                               paused: Article.true?(row["paused"]), next_read_at: Article.time(row["next_check_at"]))
        end

        # One that was going on is over: nobody reads it any more
        #
        # @param row [Hash] of the feed's runs
        # @return [Htmseek::Adopting::Read]
        def reading(row)
          state, error = row.values_at("state", "error")
          state, error = "failed", "Interrupted by a restart" unless %w[finished failed].include?(state)
          Adopting::Read.new(source: row["feed_id"], trigger: row["trigger"], state:, found: row["found"], added: row["added"], left_over: row["left_over"],
                             error:, finished_at: Article.time(row["finished_at"]), created_at: Article.time(row["created_at"]))
        end

        # @param row [Hash] of the articles of the feeds
        # @param article [Article] the one it names
        # @return [Htmseek::Adopting::Listed]
        def listed(row, article) = Adopting::Listed.new(source: row["feed_id"], key: article.pmid, at: Article.time(row["created_at"]))
      end
    end
  end
end
