# frozen_string_literal: true

module Htmseek
  module Pubmed
    # The MeSH headings that PubMed's indexers gave the articles. The feed does
    # not have them. A new article often has none for some weeks.
    class Headings < Htmseek::Enricher
      def self.about
        EnricherInfo.new(name: "headings", title: "MeSH headings", description: "PubMed adds them weeks after an article appears",
                         kinds: %w[pubmed], needs_domain: "biomedical", batch: Records::BATCH, every: 24)
      end

      # @param citation [REXML::Element]
      # @return [Array<Term>]
      def self.terms(citation)
        citation.get_elements("MeshHeadingList/MeshHeading/DescriptorName").map { Term.new(vocabulary: MESH.name, code: it.attributes["UI"], name: it.text.to_s) }
      end

      # @param stored_list [Array<Stored>]
      # @return [Hash{Integer => Enrichment, Symbol}]
      def call(stored_list)
        found = Records.of(stored_list.map(&:key)).transform_values { self.class.terms(it) }
        stored_list.to_h do |stored|
          terms = found.fetch(stored.key, [])
          [ stored.id, terms.empty? ? :later : Enrichment.new(terms:) ]
        end
      end
    end
  end
end
