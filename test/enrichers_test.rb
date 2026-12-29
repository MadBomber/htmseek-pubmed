# frozen_string_literal: true

require_relative "../../htmseek/test_helper"
require_relative "../../../lib/htmseek/contracts"
require "htmseek/http/made_up"

# PubMed's records of articles, without PubMed
module PubmedRecords
  include WebMock::API

  Pubmed = Htmseek::Pubmed

  AUTHORS = <<~XML
    <Article><AuthorList>
      <Author><LastName>Lee</LastName><ForeName>Ann</ForeName>
        <AffiliationInfo><Affiliation>Dept. of Tests, Boston, USA. Electronic address: ann@example.org.</Affiliation></AffiliationInfo>
        <AffiliationInfo><Affiliation>Test Institute, Aurora, CO, USA.</Affiliation></AffiliationInfo></Author>
      <Author><LastName>Chen</LastName><ForeName>Bo</ForeName></Author>
      <Author><CollectiveName>Study Group</CollectiveName><AffiliationInfo><Affiliation>Paris</Affiliation></AffiliationInfo></Author>
    </AuthorList></Article>
  XML
  HEADINGS = %(<MeshHeadingList><MeshHeading><DescriptorName UI="D004314">Down Syndrome</DescriptorName></MeshHeading></MeshHeadingList>)

  # Number 2 has no headings and no authors, number 3 has no record
  def record(pmid) = "<PubmedArticle><MedlineCitation><PMID>#{pmid}</PMID>#{"#{AUTHORS}#{HEADINGS}" unless pmid == "2"}</MedlineCitation></PubmedArticle>"

  def setup
    stub_request(:post, Pubmed::Records::URL.to_s).to_return do |request|
      pmids = URI.decode_www_form(request.body).to_h["id"].split(",") - [ "3" ]
      { body: "<PubmedArticleSet>#{pmids.map { record(it) }.join}</PubmedArticleSet>" }
    end
  end

  def teardown = WebMock.reset!

  def stored_list
    (1..200).map { Htmseek::Stored.new(id: 5000 + it, kind: "pubmed", key: it.to_s, title: "T", text: "x", facets: {}, people: [ Htmseek::Person.new(name: "Ann Lee") ], details: {}) }
  end
end

class PubmedHeadingsTest < Minitest::Test
  include PubmedRecords
  include Htmseek::Contracts::Enricher

  def enricher = Htmseek::Pubmed::Headings.new(Htmseek::Settings.section("pubmed"))

  def test_an_article_without_headings_is_asked_about_later
    answers = enricher.call(stored_list.first(3))

    assert_equal [ Htmseek::Term.new(vocabulary: "mesh", code: "D004314", name: "Down Syndrome") ], answers[5001].terms
    assert_equal %i[later later], answers.values_at(5002, 5003)
  end
end

class PubmedAffiliationsTest < Minitest::Test
  include PubmedRecords
  include Htmseek::Contracts::Enricher

  Affiliations = Htmseek::Pubmed::Affiliations

  def enricher = Affiliations.new(Htmseek::Settings.section("pubmed"))

  def test_it_says_where_each_author_works_as_soon_as_there_is_a_record
    answers = enricher.call(stored_list.first(3))

    assert_equal({ "Ann Lee" => [ "Dept. of Tests, Boston, USA", "Test Institute, Aurora, CO, USA" ], "Bo Chen" => [], "Study Group" => [ "Paris" ] },
                 answers[5001].people.to_h { [ it.name, it.places ] })
    assert_equal [ 5001, 5002 ], answers.keys
    assert_empty answers[5002].people
  end

  def test_what_is_known_is_not_asked_for
    known = stored_list.first.with(people: [ Htmseek::Person.new(name: "Ann Lee", places: [ "Rome" ]) ])

    assert enricher.needs?(stored_list.first)
    refute enricher.needs?(known)
  end

  def test_mail_addresses_are_left_out
    assert_equal "Duke, Durham, USA", Affiliations.clean("Duke, Durham,  USA a.b@c.edu d@e.org.")
    assert_nil Affiliations.clean("a@b.org")
    assert_nil Affiliations.clean(nil)
  end
end

class PubmedRecordsTest < Minitest::Test
  include PubmedRecords

  def test_the_request_has_the_pmids_and_nothing_about_the_user
    Pubmed::Records.fetch(%w[1 2])

    assert_equal 1, WebMock::RequestRegistry.instance.times_executed(
      WebMock::RequestPattern.new(:post, Pubmed::Records::URL, body: { "db" => "pubmed", "retmode" => "xml", "id" => "1,2" }))
  end

  def test_what_cannot_be_read_is_unavailable
    [ { status: 429 }, { body: "<html><p>no" } ].each do |answer|
      stub_request(:post, Pubmed::Records::URL.to_s).to_return(**answer)
      assert_raises(Htmseek::Unavailable) { Pubmed::Records.of(%w[1]) }
    end
    stub_request(:post, Pubmed::Records::URL.to_s).to_timeout
    assert_raises(Htmseek::Unavailable) { Pubmed::Records.of(%w[1]) }
  end
end
