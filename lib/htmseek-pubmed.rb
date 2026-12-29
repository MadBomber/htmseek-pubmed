# frozen_string_literal: true

require_relative "htmseek/pubmed"
require_relative "htmseek/pubmed/engine" if defined?(Rails::Engine)

Htmseek.register "htmseek-pubmed", title: "PubMed", role: "Saved PubMed searches as a source, with their MeSH headings and where the authors work" do |plugin|
  plugin.source       Htmseek::Pubmed::Source
  plugin.enricher     Htmseek::Pubmed::Headings
  plugin.enricher     Htmseek::Pubmed::Affiliations
  plugin.facets       Htmseek::Pubmed::FACETS
  plugin.vocabularies Htmseek::Pubmed::MESH
  plugin.settings     Pathname(__dir__).join("../config/settings.yml").expand_path
end
