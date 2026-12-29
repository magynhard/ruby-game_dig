<div align="center">
  <img src="doc/_assets/logo.png" alt="game_dig logo" width="160">
</div>

# GameDig for Ruby

[![Gem](https://img.shields.io/gem/v/game_dig?color=default&style=plastic&logo=ruby&logoColor=red)](https://rubygems.org/gems/game_dig)
![downloads](https://img.shields.io/gem/dt/game_dig?color=blue&style=plastic)
[![License: MIT](https://img.shields.io/badge/License-MIT-gold.svg?style=plastic&logo=mit)](LICENSE)

> Query game servers from Ruby powered by [node-gamedig](https://github.com/gamedig/node-gamedig) (`5.3.2`).

Uses **Nodo** with vendored `gamedig` by default (fast persistent Node.js process, no global `npm i -g gamedig` required, no global `Nodo` mutation) and also supports CLI mode (`mode: :cli` or `ENV['GAMEDIG_MODE'] = 'cli'`).

# Contents

* [Installation](#installation)
* [Usage Examples](#usage)
* [Query Parameters](#parameters)
* [Query Response](#response)
* [Error Handling](#errors)
* [RBS Types](#rbs)
* [Documentation](#documentation)
* [Contributing](#contributing)

<a name="installation"></a>
## Installation

### Prerequisites

Node.js `>= 16.20` (recommended `>= 20.x`) must be installed and available on `PATH`. A global `gamedig` CLI installation is **not** required.

### Gem

Requires Ruby `>= 3.0.0`. Add this line to your application's `Gemfile`:

```ruby
gem 'game_dig'
```

And execute:

```bash
bundle install
```

Or install it directly:

```bash
gem install game_dig
```

<a name="usage"></a>
## Usage Examples

### Default mode (`nodo`)

```ruby
require 'game_dig'

result = GameDig.query(type: 'minecraft', host: 'my-server.example.com')
puts "#{result.name}: #{result.num_players}/#{result.max_players} (#{result.ping} ms)"
```

### List supported games & protocols

```ruby
GameDig.games.key?('minecraft')    # => true
GameDig.games['q3a']['name']       # => "Quake 3: Arena"
GameDig.protocols.include?('valve') # => true
```

### Optional CLI mode (`mode: :cli` or `ENV['GAMEDIG_MODE'] = 'cli'`)

Uses a global `gamedig` executable if installed, otherwise automatically falls back to `node` executing the vendored `gamedig` CLI script:

```ruby
result = GameDig.query(type: 'q3a', host: '127.0.0.1', port: 27960, mode: :cli, debug: true)
puts result.debug
```

<a name="parameters"></a>
## Query Parameters

All `node-gamedig` options are passed in Ruby `snake_case`:

```ruby
data = GameDig.query(
  # required
  type: 'minecraft',
  host: 'my-server.example.com',
  # optional
  address: '119.212.123.34', # overrides host and skips DNS lookup
  port: 25565,               # Integer in 1..65535
  max_retries: 1,
  socket_timeout: 2000,
  attempt_timeout: 10000,
  given_port_only: false,
  ip_family: 0,              # 0 (IPv4+IPv6), 4 (IPv4), or 6 (IPv6)
  debug: false,
  request_rules: false,
  request_players: true,
  request_rules_required: false,
  request_players_required: false,
  strip_colors: true,
  port_cache: true,
  no_breadth_order: false,
  check_old_ids: false,
  mode: :nodo                # optional override: :nodo or :cli
)
# => GameDig::QueryResult
```

> **Upstream notes (`node-gamedig 5.3.2`):**
> - `max_retries: 0` is treated as falsy upstream and falls back to `1`.
> - In `nodo` mode, `debug: true` prints debug logs directly to stdout and leaves `result.debug` as `nil`.
> - In `nodo` mode, `attempt_timeout` values above `Nodo.timeout` (default `60` seconds) raise `GameDig::Error` from `Nodo::TimeoutError` first.

<a name="response"></a>
## Query Response (`GameDig::QueryResult`)

Accessors use Ruby `snake_case`: `name`, `map`, `password`, `num_players`, `max_players`, `players`, `bots`, `connect`, `ping`, `query_port`, `version`, `raw`, and `debug` (populated in CLI mode when `debug: true`).

Helpers: `#to_h`, `#to_json(*args)`, `#==` / `#eql?` / `#hash`, and `#to_s`.

```ruby
data.to_h
# =>
{
  'name' => 'My Minecraft Server',
  'map' => 'world',
  'password' => false,
  'num_players' => 5,
  'max_players' => 20,
  'players' => [{ 'name' => 'Player1', 'raw' => {} }],
  'bots' => [],
  'connect' => 'my-server.example.com:25565',
  'ping' => 45,
  'query_port' => 25565,
  'version' => '1.16.4',
  'raw' => {}
}
```

<a name="errors"></a>
## Error Handling

All gem errors inherit from `GameDig::Error < StandardError`:

* `GameDig::Error` — query failure, invalid CLI JSON, or Node.js / Nodo error.
* `GameDig::CliNotFound` — neither global `gamedig` nor `node` with vendored `gamedig` is available in CLI mode.
* `GameDig::InvalidModeError` — unsupported `mode:` or `ENV['GAMEDIG_MODE']`.

Invalid parameter types/ranges raise `ArgumentError`.

<a name="rbs"></a>
## RBS Types

Optional RBS signatures are bundled in `sig/game_dig.rbs`. Validate them locally with:

```bash
bundle exec rake rbs
```

<a name="documentation"></a>
## Documentation

- RubyDoc: https://www.rubydoc.info/gems/game_dig
- Upstream node-gamedig: https://github.com/gamedig/node-gamedig

<a name="contributing"></a>
## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/magynhard/ruby-game_dig.

This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](https://contributor-covenant.org) code of conduct.
