namespace :htmseek do
  desc "Take the feeds and articles from before there were collections over into one. Can be done again. FROM=another/development.sqlite3"
  task adopt: :environment do
    from   = ENV["FROM"].presence || ActiveRecord::Base.connection_db_config.database
    before = Time.current
    abort "The memory's tables are older than this: run bin/rails htmseek:database first." unless HTM.db.table_exists?(:htmseek_documents)
    report = Htmseek::Pubmed::Adoption.new(Htmseek::Pubmed::OldTables.new(from)).call
    moved  = Htmseek::Pubmed::OldPages.move_into(Htmseek::Pubmed::Adoption::COLLECTION[:slug])
    puts <<~DONE
      From #{from} into #{HTM.db.get(Sequel.function(:current_database))}, in #{(Time.current - before).round(1)} s.
      #{report}
      Pages of the crew that were moved: #{moved}.
    DONE
  rescue Htmseek::Pubmed::Adoption::Refused => e
    abort e.message
  end
end
