# frozen_string_literal: true

require_relative "pubmed_case"

# Who the plugin says is asking NCBI
class PubmedAskerTest < Minitest::Test
  Asker = Htmseek::Pubmed::Asker

  def test_the_program_is_named_always
    assert_equal({ tool: "htmseek-pubmed" }, Asker.parameters(env: {}, contact: nil))
  end

  def test_the_address_and_the_key_are_sent_where_there_are_any
    assert_equal({ tool: "htmseek-pubmed", email: "developer@example.org", api_key: "abc" },
                 Asker.parameters(env: { "NCBI_API_KEY" => "abc" }, contact: "developer@example.org"))
  end

  def test_a_key_of_nothing_is_none
    [ nil, "", " \n" ].each { |value| assert_nil Asker.key({ "NCBI_API_KEY" => value }) }
    assert_equal "abc", Asker.key({ "NCBI_API_KEY" => " abc\n" })
  end

  # NCBI takes no name with a space in it, and an address that is one
  def test_what_is_registered_can_be_registered
    refute_match(/\s/, Asker::TOOL)
    assert_match(/\A[^@\s]+@[^@\s]+\.[^@\s]+\z/, Asker::CONTACT) if Asker::CONTACT
  end
end
