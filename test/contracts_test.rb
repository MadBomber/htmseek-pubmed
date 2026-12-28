# frozen_string_literal: true

require_relative "../../htmseek/test_helper"
require_relative "../../../lib/htmseek/contracts"

# What the plugins that come with HTMseek promise
class PubmedSourceTest < Minitest::Test
  include Htmseek::Contracts::Source
  include WebMock::API

  WHERE = "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=100"

  def setup
    @titles = { "1" => "Knees", "2" => "Elbows" }
    stub_request(:get, WHERE).to_return { { body: feed } }
  end

  def teardown = WebMock.reset!

  def feed
    items = @titles.map do |pmid, title|
      "<item><title>#{title}</title><content:encoded><![CDATA[<p>About #{title}.</p>]]></content:encoded><dc:date>2026-01-02</dc:date>" \
        "<dc:source>J Test</dc:source><dc:identifier>pmid:#{pmid}</dc:identifier></item>"
    end
    %(<rss xmlns:content="c" xmlns:dc="d"><channel>#{items.join}</channel></rss>)
  end

  def source    = Htmseek::Pubmed::Source.new(attached(where: WHERE))
  def bad_where = "https://example.com/rss"
  def down!     = stub_request(:get, WHERE).to_timeout
  def edit!     = @titles["1"] = "Knees, corrected"
  def vanish!   = @titles.delete("2")
end

class PubmedFacetsTest < Minitest::Test
  include Htmseek::Contracts::Facets

  def facets = Htmseek::Pubmed::FACETS

  def documents
    [ Htmseek::Pubmed::Feed::Article.new(pmid: "5", title: "Knee", abstract: "It bends.", journal: "J", date: "2026-01-02", authors: [ "Ann Lee" ], doi: "10.1/a", pmcid: "PMC1").document ]
  end
end

class PubmedSettingsTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = Rails.root.join("plugins/pubmed/config/settings.yml")
end

class BiomedicalDomainTest < Minitest::Test
  include Htmseek::Contracts::Domain

  def domain = Htmseek::Biomedical::DOMAIN
end
