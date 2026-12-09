# frozen_string_literal: true

require_relative "accept"
require_relative "headers"

module AgentMarkdown
  # Include explicitly in a Rails controller. No callbacks are registered.
  module Controller
    private

    def agent_markdown_requested?(eligible:, direct: false)
      return false unless eligible && agent_markdown_safe_method?

      direct || Accept.prefer_markdown?(request.get_header("HTTP_ACCEPT"))
    end

    # Invoke after rendering, only on the app's selected public responses.
    def apply_agent_markdown_headers(canonical_url:, alternate_url:, direct: false, markdown: false)
      return unless response.successful? && agent_markdown_safe_method?

      Headers.apply(response, canonical_url: canonical_url, alternate_url: alternate_url, direct: direct, markdown: markdown)
    end

    def render_agent_markdown(body)
      raise ArgumentError, "Markdown body must be a String" unless body.is_a?(String)

      render plain: body.encode(Encoding::UTF_8), content_type: "#{Headers::MARKDOWN_TYPE}; charset=utf-8", layout: false
    end

    def agent_markdown_safe_method?
      request.get? || request.head?
    end
  end
end
