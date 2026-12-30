namespace :htmseek do
  desc "Take the feeds and articles from before there were collections over into one. Can be done again. FROM=another/development.sqlite3"
  task adopt: :environment do
    from   = ENV["FROM"].presence || Htmseek::Adopting::OldFile.own
    before = Time.current
    abort "The memory's tables are older than this: run bin/rails htmseek:database first." unless Htmseek::Adopting.ready?
    report = Htmseek::Pubmed::Adoption.new(Htmseek::Pubmed::OldTables.new(from)).call
    moved  = Htmseek::Adopting.move_pages(Htmseek::Pubmed::Adoption::COLLECTION[:slug])
    puts <<~DONE
      From #{from} into #{Htmseek::Adopting.into}, in #{(Time.current - before).round(1)} s.
      #{report}
      Pages of the crew that were moved: #{moved}.
    DONE
  rescue Htmseek::Pubmed::Adoption::Refused => e
    abort e.message
  end
end
