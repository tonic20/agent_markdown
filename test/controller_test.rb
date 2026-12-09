# frozen_string_literal: true

require "minitest/autorun"
require "action_controller"
require "action_dispatch/testing/integration"
require "rack/head"
require_relative "../lib/agent_markdown"

class AgentMarkdownFixtureController < ActionController::Base
  include AgentMarkdown::Controller

  CANONICAL = "https://example.test/"
  ALTERNATE = "https://example.test/index.md"

  def home
    direct = request.path_parameters[:explicit_markdown] == true
    markdown = agent_markdown_requested?(eligible: true, direct: direct)
    response.set_header("Link", '</assets/demo,v1.css>; rel="preload"; title="one,two"')
    response.set_header("X-Robots-Tag", "nofollow")

    if markdown
      render_agent_markdown("# Café example\n")
    else
      render html: "<main>Public example</main>".html_safe
    end

    response.set_header("Vary", request.path_parameters[:existing_vary] || "Accept-Encoding, Origin")

    # Idempotence if an application calls this in more than one place.
    2.times { advertise(direct: direct, markdown: markdown) }
  end

  def private_page
    if agent_markdown_requested?(eligible: false, direct: true)
      render_agent_markdown("Never rendered")
    else
      redirect_to "/sign-in"
    end
  end

  def status_page
    status = request.path_parameters.fetch(:status_code)
    if status == 302
      redirect_to "/sign-in"
    else
      render plain: "Fixture", status: status
    end
    response.delete_header("Vary") # isolate adapter behavior from render defaults
    advertise(direct: true, markdown: true)
  end

  def existing_links
    render_agent_markdown("# Existing links\n")
    response.set_header("Vary", "aCcEpT, ACCEPT-Encoding")
    response.set_header("Link", %(<#{CANONICAL}>; rel=canonical, <#{ALTERNATE}>; title="Note, list"; type="text/markdown"; rel=alternate))
    advertise(markdown: true)
  end

  private

  def advertise(direct: false, markdown: false)
    apply_agent_markdown_headers(canonical_url: CANONICAL, alternate_url: ALTERNATE, direct: direct, markdown: markdown)
  end
end

class ControllerTest < Minitest::Test
  ROUTES = ActionDispatch::Routing::RouteSet.new
  ROUTES.draw do
    get "/", to: "agent_markdown_fixture#home"
    post "/", to: "agent_markdown_fixture#home"
    get "/index.md", to: "agent_markdown_fixture#home", defaults: { explicit_markdown: true }
    get "/wild-vary", to: "agent_markdown_fixture#home", defaults: { existing_vary: "*" }
    get "/account", to: "agent_markdown_fixture#private_page"
    [302, 404, 500].each do |status|
      get "/status/#{status}", to: "agent_markdown_fixture#status_page", defaults: { status_code: status }
    end
    get "/existing-links", to: "agent_markdown_fixture#existing_links"
  end
  APP = Rack::Head.new(ROUTES)

  def setup
    @session = ActionDispatch::Integration::Session.new(APP)
    @session.host! "example.test"
  end

  def test_default_and_html_preferences_keep_html
    [nil, "text/html, text/markdown;q=0.5", "text/html, text/markdown", "image/png",
      'text/plain;note="before,text/markdown,after"'].each do |accept|
      response = fetch("/", accept: accept)
      assert_equal 200, response.status, accept
      assert_match(/\Atext\/html/, response.content_type)
      assert_includes response.body, "Public example"
      assert_includes response.headers["Vary"], "Accept-Encoding, Origin, Accept"
      assert_includes response.headers["Link"], "rel=\"alternate\""
      refute_includes response.headers["Link"], 'rel="canonical"'
      assert_equal "nofollow", response.headers["X-Robots-Tag"]
    end
  end

  def test_negotiated_markdown_has_both_links_and_is_not_noindexed
    response = fetch("/", accept: "text/markdown")
    assert_equal 200, response.status
    assert_equal "text/markdown; charset=utf-8", response.content_type
    assert_equal "# Café example\n", response.body
    assert_equal "Accept-Encoding, Origin, Accept", response.headers["Vary"]
    assert_equal "nofollow", response.headers["X-Robots-Tag"]
    assert_equal 1, response.headers["Link"].scan('rel="alternate"').size
    assert_equal 1, response.headers["Link"].scan('rel="canonical"').size
    assert_includes response.headers["Link"], '</assets/demo,v1.css>; rel="preload"; title="one,two"'
  end

  def test_direct_markdown_ignores_accept_and_gets_noindex_without_vary
    response = fetch("/index.md", accept: "text/html")
    assert_equal "text/markdown; charset=utf-8", response.content_type
    assert_equal "Accept-Encoding, Origin", response.headers["Vary"]
    assert_equal "nofollow, noindex", response.headers["X-Robots-Tag"]
    assert_equal 1, response.headers["Link"].scan('rel="canonical"').size
    refute_includes response.headers["Link"], 'rel="alternate"'
  end

  def test_head_matches_get_metadata_without_body
    { "/" => "nofollow", "/index.md" => "nofollow, noindex" }.each do |path, robots|
      response = fetch(path, method: :head, accept: "text/markdown")
      assert_equal 200, response.status
      assert_equal "", response.body
      assert_equal "text/markdown; charset=utf-8", response.content_type
      assert_equal robots, response.headers["X-Robots-Tag"]
    end
  end

  def test_post_is_not_negotiated_or_advertised_even_on_home
    response = fetch("/", method: :post, accept: "text/markdown")
    assert_match(/\Atext\/html/, response.content_type)
    assert_equal "Accept-Encoding, Origin", response.headers["Vary"]
    refute_includes response.headers["Link"], "alternate"
  end

  def test_private_redirect_and_errors_never_gain_negotiation_headers
    ["/account", "/status/302", "/status/404", "/status/500"].each do |path|
      response = fetch(path, accept: "text/markdown")
      assert_includes [302, 404, 500], response.status
      %w[Link Vary X-Robots-Tag].each { |name| assert_nil response.headers[name], path }
      refute_includes response.body, "Never rendered"
    end
  end

  def test_wildcard_vary_remains_wildcard
    assert_equal "*", fetch("/wild-vary").headers["Vary"]
  end

  def test_existing_links_with_quoted_commas_and_vary_are_not_duplicated
    response = fetch("/existing-links", accept: "text/markdown")
    assert_equal "aCcEpT, ACCEPT-Encoding", response.headers["Vary"]
    assert_equal 1, response.headers["Link"].scan("canonical").size
    assert_equal 1, response.headers["Link"].scan("alternate").size
    assert_includes response.headers["Link"], 'title="Note, list"'
  end

  def test_cache_can_reuse_representation_only_for_matching_accept_value
    html = fetch("/", accept: "text/html")
    md = fetch("/", accept: "text/markdown")
    assert_equal html.headers["Vary"], md.headers["Vary"]
    assert_includes md.headers["Vary"].split(/, */).map(&:downcase), "accept"
    refute_equal html.content_type, md.content_type
    assert_includes fetch("/", accept: "text/html").body, "Public example"
  end

  private

  def fetch(path, method: :get, accept: nil)
    @session.public_send(method, path, headers: (accept ? { "Accept" => accept } : {}))
    @session.response
  end
end
