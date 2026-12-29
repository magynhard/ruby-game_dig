# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2026-12-29

### Added

- `GameDig.games` (deeply frozen hash of supported `node-gamedig` games) and `GameDig.protocols` (frozen sorted list of supported protocol names).
- `GameDig.mode` reader and per-call `mode:` keyword parameter (`:nodo` or `:cli`) on `GameDig.query`.
- `GameDig::QueryResult#debug` accessor (included in `#to_h` when present), `#==` / `#eql?` / `#hash`, and `#to_s`.
- `GameDig::InvalidModeError < GameDig::Error` and `GameDig::Helper.vendored_cli_path` / `GameDig::Helper.resolve_cli_command`.
- Optional RBS type signatures in `sig/game_dig.rbs` validated via `bundle exec rake rbs`.
- `AGENTS.md` repository instructions and comprehensive RSpec specs (`spec/query_result_spec.rb`, `spec/game_dig_spec.rb`) using ephemeral-port `MockQuake3Server`.
- Project logo (`doc/_assets/logo.svg` and `doc/_assets/logo.png`) embedded in `README.md`.

### Changed

- Switched default execution mode from `'cli'` to `'nodo'` without mutating `ENV['GAMEDIG_MODE']` at require time.
- CLI mode now runs via `Open3.capture3` argument vectors (preferring global `gamedig`, falling back to `node` + vendored `bin/gamedig.js`) with `--host` and `--no-*` boolean flags.
- Loaded vendored `gamedig/dist/index.cjs` (`5.3.2`) via an absolute path in `GameDig::Nodo` using thread-safe `Nodo::Core.instance` without mutating global `Nodo.modules_root` or `Nodo.logger`.
- Moved error classes into `lib/game_dig/errors.rb` (`CliNotFound` now inherits from `GameDig::Error`) and removed unused `lib/custom_errors/`.
- Removed unused `ostruct` runtime dependency, hard-pinned `colorize` / `pry` dev dependencies, `cli/`, `rake cli*`, and unused `require 'uri'` / `'net/http'` and `Helper.port_open?`.
- Cleaned `game_dig.gemspec` (`spec.files`, metadata URIs, `bundler >= 2.0`), made `bin/console` executable, and un-ignored `doc/_assets/` in `.gitignore`.
- Rewrote `README.md` to document Nodo default mode, `games`/`protocols`/`mode`, `QueryResult`, error hierarchy, and RBS types.

### Fixed

- Fixed shell command injection in CLI mode by replacing backtick string interpolation with `Open3.capture3` argument arrays.
- Fixed `throw GameDig::CliNotFound` (causing `UncaughtThrowError`) → `raise GameDig::CliNotFound`.
- Fixed `address:` option being silently ignored in `GameDig::Nodo.query`.
- Fixed CLI boolean defaults (`request_players: false`, `strip_colors: false`, `port_cache: false`) being ignored instead of emitting `--no-*`.
- Fixed IPv6 host splitting on `:` in CLI mode by passing `--host` instead of a positional target argument.
- Fixed crash (`NoMethodError` / `JSON::ParserError`) when CLI queries failed with `debug: true`.
- Fixed `QueryResult#to_json` rejecting generator arguments (`to_json(*args)`).
- Fixed `normalize_response` coercing `nil` `numplayers`/`maxplayers` to `0` and mutating caller input hashes.
- Fixed `Helper.which` crashing on `ENV['PATH'] == nil` and matching directories.
- Made internal class helper methods genuinely private (`class << self; private`).

## [0.2.0] - 2025-10-25

### Changed

- Replaced experimental HTTP service wrapper with `nodo` using vendored `node-gamedig` 5.x.
- Returned `GameDig::QueryResult` objects instead of raw hashes.

## [0.1.0] - 2022-12-08

### Added

- Initial CLI wrapper and experimental node service wrapper based on `gamedig` 4.x.

[0.3.0]: https://github.com/magynhard/ruby-game_dig/compare/0.2.0...v0.3.0
[0.2.0]: https://github.com/magynhard/ruby-game_dig/compare/v0.1.0...0.2.0
