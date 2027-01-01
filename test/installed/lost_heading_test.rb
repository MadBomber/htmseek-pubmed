# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"

# A heading that an article of the recorded memory has no more: it goes from the article's memory and from the
# sentences taken from it, no model is asked, and nothing of any other article is touched
class LostHeadingTest < ActiveSupport::TestCase
  KEY  = "42063015".freeze # an article with six sentences taken from it
  CODE = "D001696".freeze  # Biomechanical Phenomena

  setup do
    @collection = Collection.first(slug: MemoryFixture::SLUG)
    @article    = Document.first(collection_id: @collection.id, key: KEY)
    @node       = @article.node_ids.sole
  end

  test "it goes from the memory and from its sentences, and the other headings stay" do
    within do
      heading = HTM::TagVocabulary.heading(CODE, "mesh").path
      stated  = HTM.db[:node_links].where(to_node_id: @node, kind: "derived_from").select_map(:from_node_id)
      HTM::TagPropagation.to_propositions(@node) # as HTM does when a memory is tagged
      mine    = [ @node, *stated ]
      before  = [ tags_of(mine), tags_of_others(mine) ]
      assert_equal [ 6, true ], [ stated.size, mine.all? { before.first[it].include?(heading) } ]

      asked = lose(CODE)

      now = tags_of(mine)
      assert_empty asked, "no model, and no job that would ask one"
      wanted = before.first.transform_values { it - [ heading ] }
      assert_equal wanted, now, mine.map { [ it, wanted[it] - now[it], now[it] - wanted[it] ] }.inspect
      assert_operator now[@node].size, :>, 3, "the other headings are there"
      assert_equal before.last, tags_of_others(mine), "no other memory was tagged again"
    end
  end

  private
    def within(&) = @collection.within(&)

    # Takes the heading from the article while what it has is written beside its memory, as when an enricher gives other terms
    #
    # @return [Array] what was asked of the models meanwhile
    def lose(code)
      asked   = []
      details = @article.details.to_h
      fewer   = Sequel.pg_jsonb(details.merge("terms" => details["terms"].reject { it["code"] == code }))
      note    = ->(*job, **) { asked << job }
      HTM::JobAdapter.stub(:enqueue, note) do
        HTM::JobAdapter.stub(:enqueue_parallel, note) { Htmseek::Memory::Annotation.new(@article).call { @article.update(details: fewer) } }
      end
      asked
    end

    # @return [Hash{Integer => Array<String>}]
    def tags_of(nodes) = nodes.to_h { [ it, [] ] }.merge(linked.where(node_id: nodes).select_hash_groups(:node_id, :name))

    # @return [Array<Array(Integer, Integer)>] every link of a memory to a tag that is not of these
    def tags_of_others(nodes) = HTM.db[:node_tags].exclude(node_id: nodes).order(:node_id, :tag_id).select_map(%i[node_id tag_id deleted_at])

    def linked = HTM.db[:node_tags].join(:tags, id: :tag_id).where(Sequel[:node_tags][:deleted_at] => nil).order(:name)
end
