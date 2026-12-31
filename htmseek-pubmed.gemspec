# frozen_string_literal: true

require_relative "lib/htmseek/pubmed/version"

Gem::Specification.new do |spec|
  spec.name        = "htmseek-pubmed"
  spec.version     = Htmseek::Pubmed::VERSION
  spec.authors     = [ "Dewayne VanHoozer" ]
  spec.summary     = "Saved PubMed searches as a source for HTMseek"
  spec.description = "A plugin for HTMseek, a Rails application on the HTM gem. It reads the articles of a search that somebody saved on PubMed, " \
                     "by the RSS feed that PubMed makes of it, into a collection: title, abstract, journal, date and authors, and later the MeSH headings " \
                     "and where the authors work, from PubMed's own records."
  spec.homepage    = "https://github.com/MadBomber/htmseek-pubmed"
  spec.license     = "MIT"

  # As the application. HTMseek is an application and no gem, so it is no dependency here: README.md says which
  # state of it this version is built against.
  spec.required_ruby_version = ">= 4.1"

  spec.metadata = {
    "source_code_uri"       => spec.homepage,
    "changelog_uri"         => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true",
    "allowed_push_host"     => "https://rubygems.org"
  }

  # lib/tasks has the task that takes an older installation over, which is no .rb. test/ is in it, so that the
  # application can run this plugin's own tests at the revision that it has locked
  spec.files         = Dir.chdir(__dir__) { Dir.glob(%w[lib/**/*.rb lib/tasks/**/*.rake config/**/*.yml test/**/*.rb docs/manual.md README.md CHANGELOG.md LICENSE]) }
  spec.require_paths = [ "lib" ]

  # The plugin that it declares it needs (plugin.needs): the domain of the articles, and of their MeSH headings
  spec.add_dependency "htmseek-biomedical", "~> 0.4.0"
  spec.add_dependency "rexml", ">= 3.2"
end
