# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"
require "support/alone"

# PubMed's articles are read as the biomedical domain reads them: its collection of an adopted
# database has that domain, and the MeSH headings are a step of it. So the PubMed plugin declares
# that it needs the biomedical one, and this is what the application makes of that.
#
# The application is started in a process without Bundler, which finds no gem by its name: each
# plugin is named by the folder that it is loaded from here.
class PubmedNeedsTest < ActiveSupport::TestCase
  def pubmed     = Htmseek::Plugins.home("pubmed").to_s
  def biomedical = Htmseek::Plugins.home("biomedical").to_s

  test "without the biomedical plugin the application does not start and says what to install" do
    said = Alone.start(pubmed)

    assert_equal "refused: #{Htmseek::Plugins.lacking("htmseek-pubmed", "biomedical")}", said
    assert_match "Install htmseek-biomedical", said
  end

  test "with it the application starts whichever is named first" do
    assert_equal "core biomedical pubmed", Alone.start(pubmed, biomedical)
    assert_equal "core biomedical pubmed", Alone.start(biomedical, pubmed)
  end
end
