# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/agent_markdown"

class AcceptTest < Minitest::Test
  POSITIVE = [
    "text/markdown", "TEXT/MARKDOWN", "text/markdown; charset=UTF-8",
    'text/markdown; charset="UTF-8";q=0.999, text/html;q=0.8',
    "text/html;q=0, text/*;q=1, text/markdown;q=0.5",
    "text/markdown, */*;q=0.8",
    "text/markdown, */*",
    "text/markdown;q=0.1, text/markdown;q=0.9, text/html;q=0.8",
    'text/plain;note="comma,semicolon;and \"quote\"",text/markdown',
    ", text/markdown, "
  ].freeze

  NEGATIVE = [
    nil, false, 1, "", "*/*", "text/*", "text/html", "image/png",
    "text/markdown;q=0", "text/markdown;q=.5", "text/markdown;q=1.1",
    'text/markdown; q="1"', "text/markdown;q=0.1234", "text/markdown;q=1.0000",
    "text/markdown;q=1junk", "text/markdown;q", "text/markdown;q=0;q=1",
    "text/html, text/markdown", "text/html, text/markdown;q=0.5",
    "text/markdown;q=0.2, text/*;q=0.8",
    'text/plain;note="before,text/markdown,after"',
    'text/plain;note="before;text/markdown;after"',
    'text/plain;note="ends without closing,text/markdown',
    'text/plain;note="before\",text/markdown,after"',
    "text/markdown; profile=other", "text/markdown; charset=latin-1",
    "text/markdown; charset=UTF-8; charset=latin-1",
    "text/plain\r\n,text/markdown",
    "#{'a' * 8192},text/markdown"
  ].freeze

  def test_explicit_acceptable_markdown
    POSITIVE.each { |header| assert AgentMarkdown::Accept.prefer_markdown?(header), header.inspect }
  end

  def test_html_safe_default
    NEGATIVE.each { |header| refute AgentMarkdown::Accept.prefer_markdown?(header), header.inspect }
  end
end
