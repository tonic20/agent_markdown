# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/agent_markdown"

class HeadersTest < Minitest::Test
  Response = Struct.new(:headers) do
    def successful? = true
    def get_header(name) = headers[name]
    def set_header(name, value) = headers[name] = value
  end

  Request = Struct.new(:method) do
    def get? = method == "GET"
    def head? = method == "HEAD"
  end

  Fixture = Struct.new(:request, :response) do
    include AgentMarkdown::Controller

    def advertise(**options)
      apply_agent_markdown_headers(**options)
    end
  end

  CANONICAL = "https://example.test/"
  ALTERNATE = "https://example.test/index.md"

  def setup
    @response = Response.new({ "Vary" => "Origin" })
    @fixture = Fixture.new(Request.new("GET"), @response)
  end

  def test_invalid_urls_leave_original_headers_untouched
    [
      "https://example.test/\r\nX-Test: injected",
      "https://example.test/<bad>",
      "https://example.test/>",
      "javascript:void(0)",
      "/index.md",
      "https://name:secret@example.test/index.md"
    ].each do |bad_url|
      assert_raises(ArgumentError) { @fixture.advertise(canonical_url: CANONICAL, alternate_url: bad_url) }
      assert_raises(ArgumentError) { @fixture.advertise(canonical_url: bad_url, alternate_url: ALTERNATE, markdown: true) }
      assert_equal({ "Vary" => "Origin" }, @response.headers)
    end
  end

  def test_quoted_commas_and_link_uri_commas_are_not_truncated
    @response.headers["Link"] = '</pre,load.css>; rel="preload"; title="quoted, value"'
    @fixture.advertise(canonical_url: CANONICAL, alternate_url: "https://example.test/home,other.md",
      markdown: true)
    assert_equal '</pre,load.css>; rel="preload"; title="quoted, value", ' \
      '<https://example.test/home,other.md>; rel="alternate"; type="text/markdown", ' \
      '<https://example.test/>; rel="canonical"', @response.headers["Link"]
  end

  def test_multiple_field_lines_are_combined_as_an_http_list
    @response.headers["Vary"] = ["Origin", "Accept-Encoding"]
    @response.headers["Link"] = ["</one.css>; rel=preload", '</two.css>; rel=preload; title="a, b"']
    @fixture.advertise(canonical_url: CANONICAL, alternate_url: ALTERNATE)
    assert_equal "Origin, Accept-Encoding, Accept", @response.headers["Vary"]
    assert_equal '</one.css>; rel=preload, </two.css>; rel=preload; title="a, b", ' \
      '<https://example.test/index.md>; rel="alternate"; type="text/markdown"', @response.headers["Link"]
  end

  def test_existing_canonical_is_not_conflicted
    @response.headers["Link"] = '</preferred>; title="source; name"; rel="canonical"'
    @fixture.advertise(canonical_url: CANONICAL, alternate_url: ALTERNATE, markdown: true)
    assert_includes @response.headers["Link"], '</preferred>; title="source; name"; rel="canonical"'
    assert_equal 1, @response.headers["Link"].scan('rel="canonical"').count
  end

  def test_scope_and_idempotence_of_direct_noindex
    @response.headers["X-Robots-Tag"] = "Googlebot: noindex, nofollow"
    2.times { @fixture.advertise(canonical_url: CANONICAL, alternate_url: ALTERNATE, direct: true) }
    assert_equal "Googlebot: noindex, nofollow, noindex", @response.headers["X-Robots-Tag"]
    assert_equal "Origin", @response.headers["Vary"]
    assert_equal '<https://example.test/>; rel="canonical"', @response.headers["Link"]
  end
end
