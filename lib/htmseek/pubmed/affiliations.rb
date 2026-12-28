# frozen_string_literal: true

module Htmseek
  module Pubmed
    # Where the authors of the articles work. The feed has only their names.
    class Affiliations < Htmseek::Enricher
      MAIL = /\s*(?:Electronic address:\s*)?\S+@\S+/i

      def self.about
        EnricherInfo.new(name: "affiliations", title: "Affiliations", description: "Where each author works",
                         kinds: %w[pubmed], needs_extension: "authors", batch: Records::BATCH, every: 24)
      end

      # @param stored [Stored]
      # @return [Boolean] whether there is an author of whom it is not known
      def needs?(stored) = stored.people.map(&:places).then { it.empty? || it.include?([]) }

      # An article without a record is asked about again
      #
      # @param stored_list [Array<Stored>]
      # @return [Hash{Integer => Enrichment}]
      def call(stored_list)
        found = Records.of(stored_list.map(&:key))
        stored_list.select { found.key?(it.key) }.to_h { |stored| [ stored.id, Enrichment.new(people: self.class.people(found[stored.key])) ] }
      end

      class << self
        # @param citation [REXML::Element]
        # @return [Array<Person>] the authors, called as in the feed
        def people(citation)
          places = Hash.new { |all, name| all[name] = [] }
          citation.get_elements("Article/AuthorList/Author").each { places[name(it)] |= workplaces(it) }
          places.map { |name, own| Person.new(name:, places: own) }
        end

        # @param author [REXML::Element]
        # @return [String] "Lauren T Ptomey", or the name of a group
        def name(author)
          parts    = author.elements
          personal = %w[ForeName LastName].filter_map { parts[it]&.text }.join(" ")
          personal.empty? ? parts["CollectiveName"]&.text.to_s.strip : personal
        end

        # @param author [REXML::Element]
        # @return [Array<String>]
        def workplaces(author) = author.get_elements("AffiliationInfo/Affiliation").filter_map { clean(it.text) }

        # @param text [String, nil]
        # @return [String, nil] without mail addresses, which are nobody's business here
        def clean(text)
          text.to_s.gsub(MAIL, "").gsub(/\s+/, " ").strip.sub(/[\s.;,]+\z/, "").then { it unless it.empty? }
        end
      end
    end
  end
end
