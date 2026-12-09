# frozen_string_literal: true

require "uri"
require_relative "header_list"

module AgentMarkdown
  module Headers
    MARKDOWN_TYPE = "text/markdown"
    module_function

    def apply(response, canonical_url:, alternate_url:, direct:, markdown:)
      # Validate all URLs in use before mutating any response headers. A Link
      # URI may contain commas and semicolons, but not header delimiters.
      canonical_url = public_url(canonical_url) if markdown || direct
      alternate_url = public_url(alternate_url) unless direct

      unless direct
        append_token(response, "Vary", "Accept", wildcard: true)
        append_link(response, alternate_url, "alternate", type: MARKDOWN_TYPE)
      end

      append_link(response, canonical_url, "canonical") if markdown || direct
      append_token(response, "X-Robots-Tag", "noindex") if direct
    end

    def append_token(response, name, token, wildcard: false)
      value = list_value(response, name)
      written = value.split(",").map!(&:strip)
      return if written.any? { |part| part.casecmp?(token) || (wildcard && part == "*") }

      append(response, name, token)
    end

    def append_link(response, url, relation, type: nil)
      value = list_value(response, "Link")
      links = HeaderList.split(value, 44, targets: true) || []
      return if links.any? { |link| matches?(link, url, relation, type) }

      link = %(<#{url}>; rel="#{relation}")
      link << %(; type="#{type}") if type
      append(response, "Link", link)
    end

    def matches?(link, url, relation, type)
      target = /\A\s*<([^>]*)>\s*(.*)\z/.match(link)
      return false unless target

      params = HeaderList.split(target[2], 59) || []
      attributes = params.each_with_object({}) do |param, collected|
        name, val = param.split("=", 2).map(&:strip)
        collected[name.downcase] ||= val.delete_prefix('"').delete_suffix('"') if val
      end
      return false unless attributes["rel"].to_s.downcase.split.include?(relation)

      # Preserve the application's existing canonical, even when it points
      # elsewhere. Do not send two contradictory canonical relations.
      relation == "canonical" || (target[1] == url && attributes["type"].to_s.casecmp?(type))
    end

    def append(response, name, added)
      previous = list_value(response, name)
      response.set_header(name, previous.strip.empty? ? added : "#{previous}, #{added}")
    end

    def list_value(response, name)
      value = response.get_header(name)
      value.is_a?(Array) ? value.join(", ") : value.to_s
    end

    def public_url(value)
      unless value.is_a?(String) && !value.match?(/[\x00-\x20\x7f<>"\\]/)
        raise ArgumentError, "expected an absolute HTTP(S) URL"
      end

      uri = URI.parse(value)
      return value if uri.is_a?(URI::HTTP) && uri.host && uri.userinfo.nil?

      raise ArgumentError, "expected an absolute HTTP(S) URL"
    rescue URI::InvalidURIError
      raise ArgumentError, "expected an absolute HTTP(S) URL"
    end
  end
  private_constant :Headers
end
