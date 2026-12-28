# frozen_string_literal: true

require "sequel"

module Htmseek
  module Pubmed
    # The tables that the feeds and articles were in before there were
    # collections: a SQLite file, which is only read
    class OldTables
      NAMES = %i[feeds articles feed_articles feed_runs].freeze

      # @param file [String]
      def initialize(file) = @file = file

      # @param table [Symbol] one of NAMES
      # @return [Array<Hash>] its rows by id, with String keys; none when there is no such table
      def call(table)
        Sequel.sqlite(@file, readonly: true, timezone: :utc) do |db|
          db.table_exists?(table) ? db[NAMES.find { it == table }].order(:id).map { it.transform_keys(&:to_s) } : []
        end
      end
    end
  end
end
