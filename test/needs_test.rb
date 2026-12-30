# frozen_string_literal: true

require "minitest/autorun"
require_relative "../../support/alone"

# PubMed's articles are read as the biomedical domain reads them: its collection of an adopted
# database has that domain, and the MeSH headings are a step of it
class PubmedNeedsTest < Minitest::Test
  def test_without_the_biomedical_plugin_the_application_does_not_start_and_says_what_to_install
    assert_equal "refused: htmseek-pubmed needs the plugin biomedical, which is not installed. " \
                 "Install htmseek-biomedical where HTMSEEK_PLUGINS looks (plugins/ unless it is set), or take htmseek-pubmed out.",
                 Alone.start("plugins/pubmed")
  end

  def test_with_it_the_application_starts_whichever_is_named_first
    assert_equal "core biomedical pubmed", Alone.start("plugins/pubmed", "plugins/biomedical")
    assert_equal "core biomedical pubmed", Alone.start("plugins/biomedical", "plugins/pubmed")
  end
end
