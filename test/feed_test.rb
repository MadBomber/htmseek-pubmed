# frozen_string_literal: true

require_relative "../../htmseek/test_helper"
require "htmseek/http/made_up"

# Reading the PubMed RSS feed, without the network
class PubmedFeedTest < Minitest::Test
  ITEM = <<~XML
    <item>
      <title>Trisomy 21 &amp; growth</title>
      <content:encoded><![CDATA[<div><p style="color: #4aa564;">J Test. 2026 Dec 3;1(1):1.</p><p><b>ABSTRACT</b></p><p xmlns:p1="http://pubmed.gov/pub-one">BACKGROUND: H<sub>2</sub>O at P &lt; 0.05,
      in 5 &lt; n.</p><p>CONCLUSION: It works.</p><p style="color: lightgray">PMID:<a href="https://x/?a=1&b=2">1</a> | DOI:<a href=https://doi.org/10.1/a:b>10.1/a:b</a></p></div>]]></content:encoded>
      <dc:creator>Ann Author</dc:creator>
      <dc:creator>Bo Writer</dc:creator>
      <dc:date>2026-12-03</dc:date>
      <dc:source>Journal of tests</dc:source>
      <dc:identifier>pmid:1</dc:identifier>
      <dc:identifier>doi:10.1/a:b</dc:identifier>
    </item>
  XML

  def article = Htmseek::Pubmed::Feed.parse(feed(ITEM)).first

  def test_an_article_has_the_fields_of_its_item
    assert_equal [ "1", "10.1/a:b", nil, "Journal of tests", "2026-12-03", [ "Ann Author", "Bo Writer" ] ],
                 article.to_h.values_at(:pmid, :doi, :pmcid, :journal, :date, :authors)
  end

  def test_the_document_has_the_abstract_without_citation_and_links
    document = article.document

    assert_equal [ "Trisomy 21 & growth", "BACKGROUND: H2O at P < 0.05, in 5 < n.\n\nCONCLUSION: It works.", Date.new(2026, 12, 3), "https://pubmed.ncbi.nlm.nih.gov/1/" ],
                 [ document.title, document.text, document.date, document.address ]
    assert_equal [ "Ann Author", "Bo Writer" ], document.people.map(&:name)
    assert_equal({ "pmid" => "1", "journal" => "Journal of tests", "doi" => "10.1/a:b" }, document.facets)
  end

  def test_an_article_without_an_abstract_has_its_title_for_a_text
    bare = article.with(abstract: "", date: "soon").document

    assert_equal [ bare.title, nil ], [ bare.text, bare.date ]
  end

  def test_parse_skips_repeated_articles_and_items_without_a_pmid
    assert_equal 1, Htmseek::Pubmed::Feed.parse(feed(ITEM, ITEM, "<item><title>No id</title></item>")).size
  end

  # The feed comes as bytes. An article's stamp must be the same as when it came as letters
  def test_bytes_and_letters_give_the_same_article_and_the_same_stamp
    xml    = feed(ITEM.sub("Ann Author", "Åsa Müller")).prepend(%(<?xml version="1.0" encoding="utf-8"?>\n))
    source = Htmseek::Pubmed::Source
    where  = "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=100"
    WebMock.stub_request(:get, where).to_return(body: xml, headers: { "Content-Type" => "text/xml; charset=utf-8" })
    letters, bytes = [ xml, Htmseek::Pubmed::Feed.fetch(where) ].map { Htmseek::Pubmed::Feed.parse(it).first }

    assert_equal "Åsa Müller", bytes.authors.first
    assert_equal source.stamp(letters), source.stamp(bytes)
  ensure
    WebMock.reset!
  end

  def test_abstract_of_an_item_without_content_is_empty
    assert_equal "", Htmseek::Pubmed::Feed.abstract(nil)
  end

  private

  def feed(*items)
    <<~XML
      <rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:content="http://purl.org/rss/1.0/modules/content/">
        <channel>#{items.join}</channel>
      </rss>
    XML
  end
end
