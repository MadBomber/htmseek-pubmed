# frozen_string_literal: true

require "net/http"
require "openssl"
require "rexml/document"
require "uri"

module Htmseek
  module Pubmed
    # PubMed's own records of articles, which say more than the feed does
    module Records
      URL = URI("https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi")

      # Articles asked for with one request
      BATCH = 200

      # Seconds to wait for PubMed to connect, and to send more of the records
      TIMEOUT = 60

      # What keeps the records from being read
      PROBLEMS = [ Net::HTTPExceptions, Net::ProtocolError, SocketError, SystemCallError, Timeout::Error, IOError,
                   OpenSSL::SSL::SSLError, REXML::ParseException ].freeze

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
      # @return [String] XML
      # @raise [*PROBLEMS]
      def fetch(pmids)
        request = Net::HTTP::Post.new(URL)
        request.set_form_data(db: "pubmed", retmode: "xml", id: pmids.join(","))
        options = { use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT }
        Net::HTTP.start(URL.host, URL.port, **options) { it.request(request) }.tap(&:value).body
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
