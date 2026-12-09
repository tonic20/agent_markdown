# frozen_string_literal: true

module AgentMarkdown
  # The delimiter inside a quoted string (or Link target) is data, not a split.
  module HeaderList
    module_function

    def split(value, delimiter, targets: false)
      parts = []
      start = 0
      quoted = false
      escaped = false
      in_target = false

      value.each_byte.with_index do |byte, index|
        if quoted
          if escaped
            escaped = false
          elsif byte == 92 # backslash
            escaped = true
          elsif byte == 34 # double quote
            quoted = false
          end
        elsif in_target
          in_target = false if byte == 62 # >
        elsif byte == 34
          quoted = true
        elsif targets && byte == 60 # <
          in_target = true
        elsif byte == delimiter
          parts << value.byteslice(start, index - start)
          start = index + 1
        end
      end

      return if quoted || escaped || in_target

      parts << value.byteslice(start, value.bytesize - start)
    end
  end
  private_constant :HeaderList
end
