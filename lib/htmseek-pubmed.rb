# frozen_string_literal: true

require_relative "htmseek/pubmed"

Htmseek.register "htmseek-pubmed", title: "PubMed", role: "Saved PubMed searches as a source" do |plugin|
  plugin.source       Htmseek::Pubmed::Source
  plugin.facets       Htmseek::Pubmed::FACETS
  plugin.vocabularies Htmseek::Pubmed::MESH
  plugin.settings     Pathname(__dir__).join("../config/settings.yml").expand_path
end
