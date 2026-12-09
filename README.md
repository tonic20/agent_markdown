# Agent Markdown

Offer a Markdown representation of a public Rails page without changing how
ordinary visitors get HTML. Your application chooses the routes, supplies the
content, and keeps ownership of authorization and cache policy.

Agent Markdown does not add routes or callbacks, register a Rails renderer,
convert HTML, inspect user agents, or write your robots or sitemap files.

## Install

~~~ruby
# Gemfile
gem "agent_markdown"
~~~

The Rails adapter is tested on Rails 8.0 with Ruby 3.3, and Rails 8.1 with Ruby
3.3, 3.4, and 4.0. The Accept parser has no Rails dependency.

## Provide the two representations

This example uses one content source for both formats. Use your existing
view for HTML, and either the same public content or a faithful excerpt for
Markdown. Never render private account data or turn arbitrary HTML into
Markdown automatically.

~~~ruby
# config/routes.rb
get "/", to: "pages#home"
get "/index.md", to: "pages#home",
  defaults: { agent_markdown_direct: true }, format: false

# app/controllers/pages_controller.rb
class PagesController < ApplicationController
  include AgentMarkdown::Controller

  CANONICAL = "https://example.com/"
  ALTERNATE = "https://example.com/index.md"
  TITLE = "Example"
  DESCRIPTION = "A guide to making coffee at home."

  def home
    direct = request.path_parameters[:agent_markdown_direct] == true
    eligible = direct || request.path == "/"
    markdown = agent_markdown_requested?(eligible: eligible, direct: direct)

    if markdown
      render_agent_markdown("# #{TITLE}\n\n#{DESCRIPTION}\n")
    else
      render :home, formats: [:html],
        locals: { title: TITLE, description: DESCRIPTION, alternate_url: ALTERNATE }
    end

    return unless eligible

    apply_agent_markdown_headers(canonical_url: CANONICAL, alternate_url: ALTERNATE,
      direct: direct, markdown: markdown)
  end
end
~~~

Place this Rails view tag in the public HTML page's `<head>` using your layout's
head slot. Keep your existing HTML canonical.

~~~erb
<%= tag.link(rel: "alternate", type: "text/markdown", href: alternate_url) %>
~~~

### Controller API

The three methods are private. Set eligibility and direct-route markers from
trusted route selection or application state, not query parameters. Including
the module alone has no effect on a response.

- **`agent_markdown_requested?(eligible:, direct: false)`**: only GET and
  HEAD can match. A selected direct route ignores Accept; otherwise the
  request must explicitly prefer Markdown.
- **`render_agent_markdown(body)`**: renders the given `String` as
  `text/markdown; charset=utf-8`, with no layout.
- **`apply_agent_markdown_headers(canonical_url:, alternate_url:, direct: false, markdown: false)`**:
  call after rendering an eligible response. It only updates successful
  GET and HEAD responses. The canonical page path advertises the alternate
  using `Link` and adds `Accept` to `Vary`. Markdown responses advertise
  the HTML canonical unless your app already supplied one. The direct alias
  also adds `X-Robots-Tag: noindex`; the negotiated page never adds that
  directive. Existing headers, including `Vary: *` and preload `Link`
  entries, are preserved. Use absolute HTTP(S) URLs from trusted config.

### Accept parser

`AgentMarkdown::Accept.prefer_markdown?(header)` is also available on its own.
An explicit `text/markdown` range must have positive quality. Equal preference
between explicit HTML and Markdown keeps HTML; a generic wildcard is less
specific. Wildcards alone, invalid quality and malformed quoting don't trigger
Markdown. If the same supported range appears more than once, its highest valid
quality applies.

### Cache and verify

Make sure your CDN or reverse proxy separates HTML from Markdown in its cache.
A `Vary` header is necessary for compatible caches, but your CDN may also need
a cache key policy. The direct alias is not a second page to put in a sitemap.
The gem does not make an authenticated or personalized page suitable for
shared caching.

~~~sh
curl -si https://example.com/
curl -si -H 'Accept: text/markdown' https://example.com/
curl -si -H 'Accept: text/html, text/markdown;q=0.5' https://example.com/
curl -si https://example.com/index.md
~~~

The first and third requests should return HTML; the second and fourth should
return Markdown. Check `Content-Type`, `Vary`, `Link`, and the direct alias's
`X-Robots-Tag` on live responses. This is a delivery contract, not a guarantee of
indexing or citations.

## Develop

~~~sh
bundle install
bundle exec rake test
gem build agent_markdown.gemspec
~~~

Use `ACTIONPACK_VERSION='~> 8.0.0'` when installing to run the Rails 8.0
fixture. The gem is MIT licensed.

## Author

Built by [Anton Kopylov](https://www.kopylov.net).
