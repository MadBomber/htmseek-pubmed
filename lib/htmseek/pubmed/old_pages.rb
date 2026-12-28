# frozen_string_literal: true

require "fileutils"

module Htmseek
  module Pubmed
    # What the crew wrote before there were collections lay in the folder of the pages itself
    module OldPages
      module_function

      # @param slug [String] of the collection whose they become
      # @param folder [String]
      # @return [Integer] how many were moved
      def move_into(slug, folder: Crew::Pages::FOLDER)
        loose = Dir[File.join(folder, "*.json")]
        place = File.join(folder, slug)
        FileUtils.mkdir_p(place)
        FileUtils.mv(loose, place)
        loose.size
      end
    end
  end
end
