# frozen_string_literal: true

require "rexml/document"

module Htmseek
  module Pubmed
    # PubMed's own records of articles, which say more than the feed does
    module Records
      URL = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi"

      # Articles asked for with one request
      BATCH = 200

      XML = Http::Want.new(largest: 100_000_000)

      # Seconds: to wait for PubMed to connect and to send more, and for all the records
      TIMES = { quiet: 60, longest: 300 }.freeze

      module_function

      # @param pmids [Array<String>]
      # @return [Hash{String => REXML::Element}] PMID => its citation. PubMed may not know all of them.
      # @raise [Unavailable]
      def of(pmids)
        citations(fetch(pmids))
      rescue *PROBLEMS => e
        raise Unavailable, "PubMed could not be asked: #{e.message.lines.first&.strip}"
      end

      # @param pmids [Array<String>]
      # @return [String] XML, in bytes
      # @raise [*Http::PROBLEMS]
      def fetch(pmids)
        Http::Client.new(pause: PAUSE, **TIMES).post(URL, { db: "pubmed", retmode: "xml", id: pmids.join(","), **Asker.parameters }, XML).body
      end

      # @param xml [String]
      # @return [Hash{String => REXML::Element}]
      # @raise [REXML::ParseException] when +xml+ is not XML
      def citations(xml)
        REXML::Document.new(xml).get_elements("/PubmedArticleSet/PubmedArticle/MedlineCitation").to_h { [ it.elements["PMID"].text, it ] }
      end
    end
  end
end
