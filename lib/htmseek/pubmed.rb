# frozen_string_literal: true

require "htmseek/http"
require "rexml/document"

module Htmseek
  # Articles of PubMed, found by searches that somebody saved there
  module Pubmed
    # Seconds between two requests: PubMed allows three in a second. With a key it allows more, which is not needed here
    PAUSE = 0.35

    # What keeps PubMed's XML from being read
    PROBLEMS = [ *Http::PROBLEMS, REXML::ParseException ].freeze

    # What an article has besides its title and abstract
    FACETS = [
      Facet.new(key: "pmid",    label: "PubMed number", type: :text, address: "https://pubmed.ncbi.nlm.nih.gov/%s/"),
      Facet.new(key: "journal", label: "Journal", type: :text, narrow: true),
      Facet.new(key: "doi",     label: "DOI", type: :text, address: "https://doi.org/%s"),
      Facet.new(key: "pmcid",   label: "PubMed Central", type: :text, address: "https://pmc.ncbi.nlm.nih.gov/articles/%s/")
    ].freeze

    # The headings that PubMed's indexers give the articles
    MESH = Vocabulary.new(name: "mesh", title: "MeSH", item: "heading", address: "https://meshb.nlm.nih.gov/record/ui?ui=%s")
  end
end

require_relative "pubmed/feed"
require_relative "pubmed/source"
require_relative "pubmed/asker"
require_relative "pubmed/records"
require_relative "pubmed/headings"
require_relative "pubmed/affiliations"
require_relative "pubmed/adoption"
