# frozen_string_literal: true

require "cgi/escape"
require "rexml/document"

module Htmseek
  module Pubmed
    # Reads a PubMed search's RSS feed. Nothing here needs HTM, a database or
    # a model, so each step can be tested on its own.
    module Feed
      XML = Http::Want.new(largest: 20_000_000)

      # Seconds: to wait for PubMed to connect and to send more, and for the whole feed
      TIMES = { quiet: 30, longest: 120 }.freeze

      # One article of the feed
      Article = Data.define(:pmid, :title, :abstract, :journal, :date, :authors, :doi, :pmcid) do
        # @return [String] the article's page, without the feed's tracking parameters
        def url = "https://pubmed.ncbi.nlm.nih.gov/#{pmid}/"

        # @return [Htmseek::Document] an article without an abstract has its title for a text
        def document
          Document.new(title:, text: abstract.empty? ? title : abstract, address: url, date: day, people: authors.map { Person.new(name: it) },
                       facets: { "pmid" => pmid, "journal" => journal, "doi" => doi, "pmcid" => pmcid }.compact)
        end

        # @return [Date, nil]
        def day = (Date.iso8601(date) if date.to_s.match?(/\A\d{4}-\d\d-\d\d/))
      end

      module_function

      # @param url [String]
      # @return [String] the feed's XML, in bytes: it says itself in which letters it is
      # @raise [*Http::PROBLEMS]
      def fetch(url)
        Http::Client.new(pause: PAUSE, **TIMES).get(url, XML).body
      end

      # @param xml [String]
      # @return [Array<Article>] in feed order, one per PMID
      # @raise [REXML::ParseException] when +xml+ is not XML
      def parse(xml)
        REXML::Document.new(xml).get_elements("//item").filter_map { article(it) }.uniq(&:pmid)
      end

      # @param item [REXML::Element]
      # @return [Article, nil] nil for an item without a PMID
      def article(item)
        ids  = identifiers(texts(item, "dc:identifier"))
        pmid = ids["pmid"] or return

        Article.new(pmid:, doi: ids["doi"], pmcid: ids["pmc"],
                    title: plain(texts(item, "title").first), abstract: abstract(texts(item, "content:encoded").first),
                    journal: texts(item, "dc:source").first, date: texts(item, "dc:date").first,
                    authors: texts(item, "dc:creator"))
      end

      # @return [Array<String>] the text of each +name+ element of +item+
      def texts(item, name) = item.get_elements(name).filter_map { it.text&.strip }

      # @param values [Array<String>] such as "pmid:43165077"
      # @return [Hash{String => String}] kind => id
      def identifiers(values) = values.to_h { |value| value.split(":", 2) }

      # The abstract in an item's HTML. PubMed puts a citation line before it
      # and a line of links after it, the only paragraphs with a color, and an
      # "ABSTRACT" heading.
      #
      # @param html [String, nil]
      # @return [String] its paragraphs, separated by blank lines
      def abstract(html)
        html.to_s.scan(%r{<p\b([^>]*)>(.*?)</p>}m)
            .reject { |attributes, _body| attributes.include?("color:") }
            .map { |_attributes, body| plain(body) }
            .reject { it.empty? || it == "ABSTRACT" }
            .join("\n\n")
      end

      # @param html [String, nil]
      # @return [String] without tags (H<sub>2</sub>O is H2O) and entities, on one line
      def plain(html) = CGI.unescapeHTML(html.to_s.gsub(%r{</?[a-zA-Z][^>]*>}, "")).gsub(/\s+/, " ").strip
    end
  end
end
