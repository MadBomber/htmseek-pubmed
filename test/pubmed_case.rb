# frozen_string_literal: true

require "minitest/autorun"
require "minitest/mock"
require "webmock/minitest"
require "htmseek/contracts" # of the application: its lib folder is where Ruby looks, see README.md
require_relative "../lib/htmseek-pubmed"
require "htmseek/http/made_up"

# No test asks PubMed: WebMock answers in its place, and the server's number is made up
WebMock.disable_net_connect!
