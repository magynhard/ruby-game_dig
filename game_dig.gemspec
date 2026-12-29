# frozen_string_literal: true

lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'game_dig/version'

Gem::Specification.new do |spec|
  spec.name        = 'game_dig'
  spec.version     = GameDig::VERSION
  spec.authors     = ['Matthäus Beyrle']
  spec.email       = ['game_dig.gemspec@mail.magynhard.de']
  spec.license     = 'MIT'

  spec.summary     = 'Ruby wrapper gem for node-gamedig to query game servers'
  spec.description = 'GameDig is a Ruby wrapper gem for node-gamedig (5.x) to query game servers for status, players, and metadata. Uses Nodo by default with vendored gamedig for fast repeated queries, and also supports CLI mode.'
  spec.homepage    = 'https://github.com/magynhard/ruby-game_dig'

  spec.metadata = {
    'allowed_push_host' => 'https://rubygems.org',
    'homepage_uri'      => spec.homepage,
    'source_code_uri'   => spec.homepage,
    'changelog_uri'     => "#{spec.homepage}/blob/master/CHANGELOG.md",
    'bug_tracker_uri'   => "#{spec.homepage}/issues"
  }

  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      f.match?(%r{\A(?:test|spec|features|bin|cli|playground|pkg|tmp)/}) ||
        f.match?(%r{\A\.(?:git|rspec|idea|vscode)}) ||
        f.match?(%r{\A(?:AGENTS\.md|Gemfile|Rakefile$)}) ||
        f.end_with?('.gem') ||
        f.match?(%r{\Alib/game_dig/node/(?:gamedig-example\.js|yarn\.lock)\z})
    end
  end

  spec.bindir        = 'exe'
  spec.executables   = []
  spec.require_paths = ['lib']
  spec.required_ruby_version = '>= 3.0.0'

  # Runtime dependencies
  spec.add_runtime_dependency 'nodo', '~> 1.8'

  # Development dependencies
  spec.add_development_dependency 'bundler', '>= 2.0'
  spec.add_development_dependency 'rake',    '>= 10.0'
  spec.add_development_dependency 'rspec',   '>= 3.0'
end
