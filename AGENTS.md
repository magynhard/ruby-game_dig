# Repository Instructions

## Setup And Checks

- Install dependencies with `bundle install` (Node.js `>= 16.20` / `>= 20` required on `PATH`).
- Run the RSpec suite with `bundle exec rspec --order rand`.
- Validate optional RBS signatures with `bundle exec rake rbs`.

## Architecture And Conventions

- Default mode is `nodo` (loads vendored `gamedig 5.3.2` `dist/index.cjs` via an absolute path using thread-safe `Nodo::Core.instance`); never mutate global `Nodo.modules_root`, `Nodo.logger`, or `ENV['GAMEDIG_MODE']` at require time.
- CLI mode (`mode: :cli` or `ENV['GAMEDIG_MODE'] = 'cli'`) executes via `Open3.capture3` argument arrays with `--host` and `--no-*` boolean flags, preferring global `gamedig` and falling back to `node` + vendored `bin/gamedig.js`.
- Keep internal class helper methods truly private inside `class << self; private`.
- `spec/mock/quake3_server.rb` binds ephemeral UDP port `0` by default and stays silent unless `ENV['DEBUG']` is set.
- Brand logo assets live in `doc/_assets/` (`logo.svg`, `logo.png`) once selected and are referenced from `README.md`.
