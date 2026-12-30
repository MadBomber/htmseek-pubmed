# frozen_string_literal: true

module Htmseek
  module Pubmed
    class Adoption
      # What PubMed was asked for after an article was read: where its authors work, and its MeSH headings.
      # The memory knows both, so the enrichers are said to have given them, and PubMed is not asked again.
      module Gifts
        module_function

        # @param _document [Htmseek::Adopting::Document]
        # @param memory [Htmseek::Adopting::Remembered, nil] nil when it is gone
        # @return [Hash{String => Hash}] name of an enricher => what it would have given
        def of(_document, memory)
          return {} unless memory

          people = memory.metadata["affiliations"]&.map { |name, own| { "name" => name, "places" => own.to_a } }
          terms  = memory.terms
          { Affiliations => people && { "people" => people }, Headings => ({ "terms" => terms } unless terms.empty?) }.compact.transform_keys { it.about.name }
        end

        # A document that was taken over before the two were kept apart has the workplaces of its authors
        # among what the feed brought, which has names only: the next reading would have taken them away
        #
        # @param own [Hash] "facets" and "details" that the feed is said to have brought
        # @return [Array(Hash, Hash)] what a feed does bring, and what of it the enricher gave
        def apart(own)
          people = own["details"]["people"].to_a
          return [ own, {} ] if people.empty?

          mixed = people.any? { it["places"].present? }
          [ { **own, "details" => { **own["details"], "people" => people.map { it.merge("places" => []) } } },
            mixed ? { Affiliations.about.name => { "people" => people } } : {} ]
        end
      end
    end
  end
end
