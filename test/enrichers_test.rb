# frozen_string_literal: true

require_relative "pubmed_case"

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

  SECRET = "made-up-key-0123456789"

  # @param key [String, nil] what NCBI_API_KEY is meanwhile
  def with_key(key)
    name   = Pubmed::Asker::KEY
    before = ENV[name]
    ENV[name] = key
    yield
  ensure
    ENV[name] = before
  end

  def test_the_request_has_the_pmids_and_the_program_and_nothing_about_the_user
    with_key(nil) { Pubmed::Records.fetch(%w[1 2]) }

    asked = { "db" => "pubmed", "retmode" => "xml", "id" => "1,2", "tool" => "htmseek-pubmed", "email" => Pubmed::Asker::CONTACT }.compact
    assert_equal 1, WebMock::RequestRegistry.instance.times_executed(WebMock::RequestPattern.new(:post, Pubmed::Records::URL, body: asked))
  end

  # An address is in the logs of every server on the way
  def test_a_key_goes_with_the_form_and_not_in_the_address
    with_key(SECRET) { Pubmed::Records.fetch(%w[1]) }

    assert_requested(:post, Pubmed::Records::URL, times: 1) do |request|
      URI.decode_www_form(request.body).to_h["api_key"] == SECRET && !request.uri.to_s.include?(SECRET) && !request.headers.to_s.include?(SECRET)
    end
  end

  # NCBI's answer to a key that it does not know has the key in it, and what went wrong is shown on a page
  def test_what_went_wrong_does_not_tell_the_key
    [ { status: 400, body: %({"error":"API key invalid","api-key":"#{SECRET}"}) }, { status: 429, body: SECRET }, { body: "<html><p>#{SECRET}" }, { body: "<#{SECRET}" } ].each do |answer|
      stub_request(:post, Pubmed::Records::URL.to_s).to_return(**answer)
      error = with_key(SECRET) { assert_raises(Htmseek::Unavailable) { Pubmed::Records.of(%w[1]) } }

      refute_includes error.message, SECRET, answer.inspect
    end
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
