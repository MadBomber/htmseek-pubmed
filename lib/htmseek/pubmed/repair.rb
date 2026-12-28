# frozen_string_literal: true

module Htmseek
  module Pubmed
    class Adoption
      # A document that was taken over before it was kept apart what the feed
      # brought and what PubMed was asked for later. The workplaces of its authors
      # were written among what the feed brought, which has names only, so the next
      # reading would have taken them away. Now they are what the enricher gave.
      #
      # Everything can be done again: what is as it should be is left alone.
      class Repair
        # @param pairs [Hash{::Document => Adopted}]
        # @return [Hash{String => Integer}] name of an enricher or "stamps" => how many documents were otherwise
        def self.all(pairs)
          moved   = pairs.flat_map { |document, adopted| new(document, adopted.gifts).call }
          stamped = pairs.count { |document, adopted| stamp(document, adopted.article.stamp) }
          { **moved.tally, "stamps" => stamped }.select { |_, count| count.positive? }
        end

        # Without a stamp, the next reading would take the article for changed
        #
        # @return [Boolean] whether it had none
        def self.stamp(document, stamp) = document.listings_dataset.where(stamp: nil).update(stamp:).positive?

        # @param document [::Document]
        # @param gifts [Hash] see Adopted#gifts
        def initialize(document, gifts)
          @document = document
          @gifts    = gifts
        end

        # Within a change of the store
        #
        # @return [Array<String>] names of the enrichers whose gifts are apart now
        def call
          @document.lock!
          missing = gifts.except(*given)
          return [] if missing.empty? && !mixed?

          own = feeds_own
          Memory::Annotation.new(@document).call do
            missing.each { |enricher, gave| note(enricher, gave) }
            @document.fill(own)
          end
          missing.keys
        end

        private

        # @return [Array<Hash>] the authors, as if the feed had brought all that is known of them
        def people = @document.own["details"]["people"].to_a

        def mixed? = people.any? { it["places"].present? }

        # What the memory says comes first: a reading may have taken it from the document already
        def gifts = { **(mixed? ? { Affiliations.about.name => { "people" => people } } : {}), **@gifts }

        # @return [Array<String>] names of the enrichers that gave something
        def given = @document.enrichments_dataset.select_hash(:enricher, :gave).reject { |_, gave| gave.empty? }.keys

        # @return [Hash] "facets" and "details", without what a feed does not have
        def feeds_own
          own    = @document.own
          people = self.people.map { it.merge("places" => []) }
          people.empty? ? own : { **own, "details" => { **own["details"], "people" => people } }
        end

        def note(enricher, gave)
          now  = Time.now
          done = { gave: Sequel.pg_jsonb(gave), state: "done", done_at: now, next_at: nil, error: nil }
          ::Enrichment.dataset.insert_conflict(target: %i[document_id enricher], update: { **done, updated_at: now })
                      .insert(document_id: @document.id, enricher:, **done)
        end
      end
    end
  end
end
