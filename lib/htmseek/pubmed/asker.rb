# frozen_string_literal: true

module Htmseek
  module Pubmed
    # Who asks NCBI's E-utilities. NCBI wants to know the program and how to reach who made it, and gives whoever
    # has a key a limit of their own. All of it goes with the form of a request, never in an address.
    module Asker
      # The name of this program, as it is registered with NCBI
      TOOL = "htmseek-pubmed"

      # The address of who develops this program, as it is registered with NCBI with the name. Not that of who runs
      # it: nothing is sent about them
      CONTACT = "dvanhoozer@gmail.com"

      # The variable of the environment with the key of who runs it. It is no setting: those are in a table, and on a page
      KEY = "NCBI_API_KEY"

      module_function

      # @param env [#[]]
      # @param contact [String, nil]
      # @return [Hash{Symbol => String}] what goes with a request; only what there is
      def parameters(env: ENV, contact: CONTACT) = { tool: TOOL, email: contact, api_key: key(env) }.compact

      # @param env [#[]]
      # @return [String, nil] nil also for one of nothing but spaces
      def key(env = ENV) = env[KEY].to_s.strip.then { it unless it.empty? }
    end
  end
end
