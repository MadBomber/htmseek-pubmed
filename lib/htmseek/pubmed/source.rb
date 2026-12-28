# frozen_string_literal: true

require "digest"
require "openssl"
require "socket"

module Htmseek
  module Pubmed
    # A saved search, read as the RSS feed that PubMed makes of it. The feed has
    # the newest articles only, so one that is missing there is not gone.
    class Source < Htmseek::Source
      # Only PubMed's own search feeds are read, so that an address typed into a
      # form cannot make the server ask anything else
      ADDRESS = %r{\Ahttps://pubmed\.ncbi\.nlm\.nih\.gov/rss/search/([\w-]+)/?(?:\?[^\s#]*)?\z}
      EXAMPLE = "https://pubmed.ncbi.nlm.nih.gov/rss/search/…"

      # What keeps the feed from being read
      PROBLEMS = [ OpenURI::HTTPError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError, REXML::ParseException ].freeze

      def self.about
        SourceInfo.new(kind: "pubmed", title: "PubMed", description: "Saved PubMed searches, read as RSS", noun: "saved searches",
                       where_label: "RSS link from PubMed",
                       where_hint: "On PubMed: search, choose “Create RSS” under the search box, set the number of items, and copy the link.",
                       limit_setting: "limit", corpus: "PubMed", text: "abstract")
      end

      def self.check(where) = where.to_s.match?(ADDRESS) ? [] : [ "must be a PubMed search feed, such as #{EXAMPLE}" ]

      # The same search is one, whatever follows it
      def self.place(where) = where.to_s[ADDRESS, 1] || super

      # @param article [Feed::Article]
      # @return [String]
      def self.stamp(article) = Digest::SHA256.hexdigest(article.to_h.inspect)

      def list
        entries = articles.map { |article| Entry.new(key: article.pmid, stamp: self.class.stamp(article), document: article.document) }
        Listing.new(entries:, complete: false)
      end

      # Not asked by the core, as the listing brings every document
      def fetch(entry)
        key   = entry.key
        found = articles.find { it.pmid == key } or raise Gone, "#{key} is not in the feed any more"
        found.document
      end

      private

      # @return [Array<Feed::Article>]
      # @raise [Unavailable]
      def articles
        Feed.parse(Feed.fetch(attached.where))
      rescue *PROBLEMS => e
        raise Unavailable, "PubMed could not be read: #{e.message.lines.first&.strip}"
      end
    end
  end
end
