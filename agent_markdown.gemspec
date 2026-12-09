# frozen_string_literal: true

require_relative "lib/agent_markdown/version"

Gem::Specification.new do |spec|
  spec.name = "agent_markdown"
  spec.version = AgentMarkdown::VERSION
  spec.authors = ["Anton Kopylov"]
  spec.summary = "Opt-in Markdown representations for public Rails pages"
  spec.description = "Negotiate and advertise an explicitly supplied Markdown representation of a public page, without adding routes, middleware, or global Rails configuration."
  spec.homepage = "https://www.kopylov.net"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3"
  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/tonic20/agent_markdown",
    "changelog_uri" => "https://github.com/tonic20/agent_markdown/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true"
  }
  spec.files = [
    "README.md", "CHANGELOG.md", "LICENSE.txt",
    "lib/agent_markdown.rb",
    "lib/agent_markdown/accept.rb",
    "lib/agent_markdown/controller.rb",
    "lib/agent_markdown/header_list.rb",
    "lib/agent_markdown/headers.rb",
    "lib/agent_markdown/version.rb"
  ]
  spec.require_paths = ["lib"]
end
