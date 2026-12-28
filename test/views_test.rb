# frozen_string_literal: true

require_relative "../../htmseek/test_helper"
require_relative "../../../lib/htmseek/contracts"

class PubmedViewsTest < Minitest::Test
  include Htmseek::Contracts::Views

  def views       = Htmseek.registry.views(:observatory, domain: "biomedical", kinds: %w[pubmed]).select { it.id.start_with?("pubmed.") }
  def assets      = Rails.root.join("plugins/pubmed/public")
  def plugin_name = "pubmed"

  def test_the_journals_are_only_for_collections_that_read_pubmed
    assert_equal [ %w[pubmed.journals], [ "pubmed" ] ], [ views.map(&:id), views.flat_map(&:kinds) ]
  end
end
