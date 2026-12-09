# frozen_string_literal: true

require_relative "header_list"

module AgentMarkdown
  module Accept
    MARKDOWN = "text/markdown"
    HTML = %w[text/html text/* */*].freeze
    TOKEN = /[!#$%&'*+\-.^_\x60|~0-9A-Za-z]+/
    QUOTED = /"(?:[^"\\]|\\[^\r\n])*"/
    PARAMETER = /\A(#{TOKEN})\s*=\s*(#{TOKEN}|#{QUOTED})\z/
    QUALITY = /\A(?:0(?:\.[0-9]{0,3})?|1(?:\.0{0,3})?)\z/
    MAX_BYTES = 8192
    private_constant :MARKDOWN, :HTML, :TOKEN, :QUOTED, :PARAMETER, :QUALITY, :MAX_BYTES

    module_function

    # Prefer Markdown only if it is named explicitly with positive weight.
    # HTML wins equal concrete offers; a generic wildcard is less specific.
    def prefer_markdown?(header)
      return false unless header.is_a?(String) && header.bytesize <= MAX_BYTES

      value = header.b
      return false if value.match?(/[\x00-\x08\x0a-\x1f\x7f]/)

      ranges = HeaderList.split(value, 44) # ,
      return false unless ranges

      weights = {}
      ranges.each do |range|
        parts = HeaderList.split(range, 59).map!(&:strip) # ;
        type = parts.shift.downcase
        next unless type == MARKDOWN || HTML.include?(type)

        weight = quality(parts)
        next unless weight

        weights[type] = [weights.fetch(type, 0), weight].max
      end

      markdown = weights.fetch(MARKDOWN, 0)
      html_type = HTML.find { |type| weights.key?(type) }
      html = html_type ? weights[html_type] : 0
      markdown.positive? && (markdown > html || (markdown == html && html_type != "text/html"))
    end

    def quality(params)
      weight = 1000
      saw_quality = false
      saw_charset = false

      params.each do |param|
        match = PARAMETER.match(param)
        return unless match

        name, val = match.captures
        case name.downcase
        when "q"
          return if saw_quality || !QUALITY.match?(val)

          whole, fraction = val.split(".", 2)
          weight = whole.to_i * 1000 + fraction.to_s.ljust(3, "0").to_i
          saw_quality = true
        else
          next if saw_quality # Accept extensions don't constrain the media type.
          return unless name.casecmp?("charset") && !saw_charset && /\A(?:"utf-8"|utf-8)\z/i.match?(val)

          saw_charset = true
        end
      end

      weight
    end
    private_class_method :quality
  end
end
