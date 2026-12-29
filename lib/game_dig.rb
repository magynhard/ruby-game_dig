# frozen_string_literal: true

require 'json'
require 'open3'

require_relative 'game_dig/version'
require_relative 'game_dig/errors'
require_relative 'game_dig/helper'
require_relative 'game_dig/query_result'
require_relative 'game_dig/nodo'

# Ruby wrapper gem for `node-gamedig` (5.x) to query game servers.
# Uses Nodo (with vendored `gamedig`) by default for fast repeated queries,
# and optionally supports CLI mode via `mode: :cli` or `ENV['GAMEDIG_MODE'] = 'cli'`.
#
# @example Query a game server (default Nodo mode)
#   result = GameDig.query(type: 'minecraft', host: 'my-server.example.com')
#   puts "#{result.name}: #{result.num_players}/#{result.max_players}"
#
# @example List supported games and protocols
#   GameDig.games.key?('minecraft') # => true
#   GameDig.protocols.include?('valve') # => true
module GameDig
  # Default execution mode when neither `mode:` nor `ENV['GAMEDIG_MODE']` is set.
  DEFAULT_MODE = 'nodo'

  # Supported execution modes.
  SUPPORTED_MODES = %w[nodo cli].freeze

  # Legacy marker separating debug logs from JSON output on single-attempt CLI queries.
  DEBUG_MESSAGE_END = 'Q#0 Query was successful'

  # Line-anchored regex matching `Q#<n> Query was successful` across multi-attempt CLI queries.
  DEBUG_END_REGEX = /^Q#\d+ Query was successful\r?\n/

  VALID_IP_FAMILIES = [0, 4, 6, '0', '4', '6'].freeze
  METADATA_MUTEX = Mutex.new
  private_constant :DEBUG_END_REGEX, :VALID_IP_FAMILIES, :METADATA_MUTEX

  BOOLEAN_CLI_FLAGS = {
    given_port_only: 'givenPortOnly',
    debug: 'debug',
    request_rules: 'requestRules',
    request_players: 'requestPlayers',
    request_rules_required: 'requestRulesRequired',
    request_players_required: 'requestPlayersRequired',
    strip_colors: 'stripColors',
    port_cache: 'portCache',
    no_breadth_order: 'noBreadthOrder',
    check_old_ids: 'checkOldIDs'
  }.freeze

  # Return the active execution mode (`'nodo'` by default when `ENV['GAMEDIG_MODE']` is unset/empty).
  #
  # @return [String]
  def self.mode
    env_mode = ENV['GAMEDIG_MODE']
    return DEFAULT_MODE if env_mode.nil? || env_mode.empty?

    env_mode.to_s
  end

  # Return the deeply frozen hash of games supported by vendored `node-gamedig`.
  #
  # @return [Hash{String => Hash{String => Object}}]
  # @raise [GameDig::Error] if querying Nodo fails
  #
  # @example
  #   GameDig.games['q3a']['name'] # => "Quake 3: Arena"
  def self.games
    METADATA_MUTEX.synchronize do
      @games ||= deep_freeze(GameDig::Nodo.games)
    end
  end

  # Return the frozen, sorted array of protocol names supported by vendored `node-gamedig`.
  #
  # @return [Array<String>]
  # @raise [GameDig::Error] if querying Nodo fails
  #
  # @example
  #   GameDig.protocols # => ["altvmp", "armagetron", ...]
  def self.protocols
    METADATA_MUTEX.synchronize do
      @protocols ||= GameDig::Nodo.protocols.map { |name| name.dup.freeze }.freeze
    end
  end

  # Query a game server for status, player counts, and metadata.
  #
  # Upstream `node-gamedig` notes:
  # - `max_retries: 0` is treated as falsy by `node-gamedig 5.3.2` and falls back to `1`.
  # - In `nodo` mode, `debug: true` prints debug logs directly to stdout and leaves {QueryResult#debug} `nil`.
  # - In `nodo` mode, `attempt_timeout` values exceeding `Nodo.timeout` (default `60s`) hit `Nodo::TimeoutError` first.
  #
  # @param type [String] game type ID (from {GameDig.games}) or `protocol-[name]`
  # @param host [String] hostname or IP address of the server
  # @param address [String, nil] override IP address, skipping DNS resolution
  # @param port [Integer, nil] connection or query port (`1..65535`)
  # @param max_retries [Integer, nil] number of retry attempts (`>= 0`)
  # @param socket_timeout [Numeric, nil] per-packet timeout in milliseconds (`> 0`)
  # @param attempt_timeout [Numeric, nil] total attempt timeout in milliseconds (`> 0`)
  # @param given_port_only [Boolean, nil] only query the specified port
  # @param ip_family [Integer, String, nil] DNS IP family (`0`, `4`, or `6`)
  # @param debug [Boolean, nil] enable verbose debug output (captured in {QueryResult#debug} in CLI mode)
  # @param request_rules [Boolean, nil] fetch server rules where supported
  # @param request_players [Boolean, nil] fetch player list where supported
  # @param request_rules_required [Boolean, nil] require rules response
  # @param request_players_required [Boolean, nil] require players response
  # @param strip_colors [Boolean, nil] strip protocol color codes
  # @param port_cache [Boolean, nil] cache successful query ports
  # @param no_breadth_order [Boolean, nil] retry each attempt sequentially
  # @param check_old_ids [Boolean, nil] also check legacy game IDs
  # @param mode [String, Symbol, nil] optional per-call mode override (`:nodo` or `:cli`)
  # @return [GameDig::QueryResult]
  # @raise [ArgumentError] on invalid parameter types or ranges
  # @raise [GameDig::InvalidModeError] if the selected mode is not `'nodo'` or `'cli'`
  # @raise [GameDig::CliNotFound] in CLI mode when neither `gamedig` nor `node` is available
  # @raise [GameDig::Error] when the query fails
  #
  # @example Query a Quake 3: Arena server
  #   GameDig.query(type: 'q3a', host: '127.0.0.1', port: 27960)
  #
  # @example Force CLI mode for a single query
  #   GameDig.query(type: 'q3a', host: '127.0.0.1', port: 27960, mode: :cli, debug: true)
  def self.query(
    type:,
    host:,
    address: nil,
    port: nil,
    max_retries: nil,
    socket_timeout: nil,
    attempt_timeout: nil,
    given_port_only: nil,
    ip_family: nil,
    debug: nil,
    request_rules: nil,
    request_players: nil,
    request_rules_required: nil,
    request_players_required: nil,
    strip_colors: nil,
    port_cache: nil,
    no_breadth_order: nil,
    check_old_ids: nil,
    mode: nil
  )
    frozen_type, frozen_host, frozen_address = validate_query_args!(
      type: type,
      host: host,
      address: address,
      port: port,
      max_retries: max_retries,
      socket_timeout: socket_timeout,
      attempt_timeout: attempt_timeout,
      ip_family: ip_family,
      booleans: {
        given_port_only: given_port_only,
        debug: debug,
        request_rules: request_rules,
        request_players: request_players,
        request_rules_required: request_rules_required,
        request_players_required: request_players_required,
        strip_colors: strip_colors,
        port_cache: port_cache,
        no_breadth_order: no_breadth_order,
        check_old_ids: check_old_ids
      }
    )

    normalized_ip_family = ip_family.nil? ? nil : ip_family.to_i
    effective_mode = (mode.nil? ? self.mode : mode.to_s).downcase

    result = case effective_mode
             when 'nodo'
               perform_nodo_query(
                 type: frozen_type, host: frozen_host, address: frozen_address, port: port,
                 max_retries: max_retries, socket_timeout: socket_timeout,
                 attempt_timeout: attempt_timeout, given_port_only: given_port_only,
                 ip_family: normalized_ip_family, debug: debug,
                 request_rules: request_rules, request_players: request_players,
                 request_rules_required: request_rules_required,
                 request_players_required: request_players_required,
                 strip_colors: strip_colors, port_cache: port_cache,
                 no_breadth_order: no_breadth_order, check_old_ids: check_old_ids
               )
             when 'cli'
               perform_cli_query(
                 type: frozen_type, host: frozen_host, address: frozen_address, port: port,
                 max_retries: max_retries, socket_timeout: socket_timeout,
                 attempt_timeout: attempt_timeout, given_port_only: given_port_only,
                 ip_family: normalized_ip_family, debug: debug,
                 request_rules: request_rules, request_players: request_players,
                 request_rules_required: request_rules_required,
                 request_players_required: request_players_required,
                 strip_colors: strip_colors, port_cache: port_cache,
                 no_breadth_order: no_breadth_order, check_old_ids: check_old_ids
               )
             else
               raise GameDig::InvalidModeError,
                     "Unsupported GAMEDIG_MODE: #{effective_mode.inspect}. Supported modes are: #{SUPPORTED_MODES.join(', ')}."
             end

    GameDig::QueryResult.new(result)
  end

  class << self
    private

    def validate_query_args!(type:, host:, address:, port:, max_retries:, socket_timeout:, attempt_timeout:, ip_family:, booleans:)
      frozen_type = validate_target_string!(type, 'type')
      frozen_host = validate_target_string!(host, 'host')
      frozen_address = address.nil? ? nil : validate_target_string!(address, 'address')

      unless port.nil? || (port.is_a?(Integer) && (1..65_535).cover?(port))
        raise ArgumentError, "Option 'port' must be nil or an Integer in 1..65535, got #{port.inspect}."
      end

      unless max_retries.nil? || (max_retries.is_a?(Integer) && max_retries >= 0)
        raise ArgumentError, "Option 'max_retries' must be nil or a non-negative Integer, got #{max_retries.inspect}."
      end

      validate_positive_timeout!(socket_timeout, 'socket_timeout')
      validate_positive_timeout!(attempt_timeout, 'attempt_timeout')

      unless ip_family.nil? || VALID_IP_FAMILIES.any? { |valid| valid.eql?(ip_family) }
        raise ArgumentError, "Option 'ip_family' must be nil, 0, 4, or 6, got #{ip_family.inspect}."
      end

      booleans.each do |name, value|
        unless value.nil? || true.equal?(value) || false.equal?(value)
          raise ArgumentError, "Option '#{name}' must be nil, true, or false, got #{value.inspect}."
        end
      end

      [frozen_type, frozen_host, frozen_address]
    end

    def validate_target_string!(value, name)
      unless value.is_a?(String)
        raise ArgumentError, "Parameter '#{name}' must be a non-empty String, got #{value.inspect}."
      end

      frozen = String.new(value).freeze
      if frozen.strip.empty? || frozen.start_with?('-') || frozen.match?(/[\u0000-\u001f\u007f]/)
        raise ArgumentError, "Parameter '#{name}' must be a valid non-empty String without leading '-' or control characters, got #{value.inspect}."
      end

      frozen
    end

    def validate_positive_timeout!(value, name)
      return if value.nil?

      supported = value.is_a?(Integer) || value.is_a?(Float)
      if !supported || (value.is_a?(Float) && !value.finite?) || value <= 0
        raise ArgumentError, "Option '#{name}' must be nil or a positive finite Integer/Float, got #{value.inspect}."
      end
    end

    def perform_cli_query(
      type:, host:, address:, port:, max_retries:, socket_timeout:, attempt_timeout:,
      given_port_only:, ip_family:, debug:, request_rules:, request_players:,
      request_rules_required:, request_players_required:, strip_colors:, port_cache:,
      no_breadth_order:, check_old_ids:
    )
      base_cmd = GameDig::Helper.resolve_cli_command
      if base_cmd.nil?
        raise GameDig::CliNotFound, "Neither 'gamedig' CLI nor Node.js with vendored gamedig is available on PATH."
      end

      # Use --key=value for string targets so minimist never parses values as flags.
      args = ["--type=#{type}", "--host=#{host}"]
      args << "--address=#{address}" unless address.nil?
      args.push('--port', port.to_s) unless port.nil?
      args.push('--maxRetries', max_retries.to_s) unless max_retries.nil?
      args.push('--socketTimeout', socket_timeout.to_s) unless socket_timeout.nil?
      args.push('--attemptTimeout', attempt_timeout.to_s) unless attempt_timeout.nil?
      args.push('--ipFamily', ip_family.to_s) unless ip_family.nil?

      flag_values = {
        given_port_only: given_port_only,
        debug: debug,
        request_rules: request_rules,
        request_players: request_players,
        request_rules_required: request_rules_required,
        request_players_required: request_players_required,
        strip_colors: strip_colors,
        port_cache: port_cache,
        no_breadth_order: no_breadth_order,
        check_old_ids: check_old_ids
      }
      BOOLEAN_CLI_FLAGS.each do |key, flag|
        value = flag_values[key]
        next if value.nil?

        args << (value ? "--#{flag}" : "--no-#{flag}")
      end

      stdout, stderr, status = Open3.capture3(*base_cmd, *args)
      parse_cli_output(stdout, stderr, status, debug: true.equal?(debug))
    rescue Errno::ENOENT => e
      raise GameDig::CliNotFound, "Failed to execute '#{base_cmd&.first || 'gamedig'}': #{e.message}"
    rescue SystemCallError => e
      raise GameDig::Error, "Failed to execute gamedig CLI: #{e.message}"
    end

    def parse_cli_output(stdout, stderr, status, debug:)
      unless status.success?
        detail = stderr.to_s.strip
        detail = stdout.to_s.strip if detail.empty?
        if detail.empty?
          detail = status.exitstatus.nil? ? "CLI terminated by signal #{status.termsig}" : "CLI exited with status #{status.exitstatus}"
        end
        raise GameDig::Error, detail
      end

      debug_log = nil
      json_payload = stdout

      if debug
        debug_log, json_payload = split_cli_debug_output(stdout, stderr)
      end

      response = JSON.parse(json_payload)
      unless response.is_a?(Hash)
        raise GameDig::Error, "Unexpected CLI response type: #{response.class}"
      end

      raise GameDig::Error, response['error'].to_s if response['error']

      response['debug'] = debug_log if debug
      normalize_response(response)
    rescue JSON::ParserError => e
      detail = stderr.to_s.strip
      detail = stdout.to_s.strip if detail.empty?
      message = detail.empty? ? "Failed to parse gamedig CLI JSON: #{e.message}" : "Failed to parse gamedig CLI JSON: #{detail}"
      raise GameDig::Error, message
    end

    def split_cli_debug_output(stdout, stderr)
      split_at = nil
      stdout.scan(DEBUG_END_REGEX) do
        match = Regexp.last_match
        candidate_pos = match.end(0)
        split_at = candidate_pos if stdout[candidate_pos..].lstrip.start_with?('{')
      end

      if split_at.nil?
        detail = stderr.to_s.strip
        detail = stdout.to_s.strip if detail.empty?
        raise GameDig::Error, detail
      end

      [stdout[0...split_at].chomp, stdout[split_at..]]
    end

    def perform_nodo_query(
      type:, host:, address:, port:, max_retries:, socket_timeout:, attempt_timeout:,
      given_port_only:, ip_family:, debug:, request_rules:, request_players:,
      request_rules_required:, request_players_required:, strip_colors:, port_cache:,
      no_breadth_order:, check_old_ids:
    )
      result = GameDig::Nodo.query(
        type, host, address, port, max_retries, socket_timeout, attempt_timeout,
        given_port_only, ip_family, debug, request_rules, request_players,
        request_rules_required, request_players_required, strip_colors, port_cache,
        no_breadth_order, check_old_ids
      )
      normalize_response(result)
    end

    def normalize_response(response)
      normalized = response.dup
      if normalized.key?('queryPort') && !normalized.key?('query_port')
        normalized['query_port'] = coerce_optional_int(normalized.delete('queryPort'))
      end
      if normalized.key?('maxplayers')
        normalized['max_players'] = coerce_optional_int(normalized.delete('maxplayers'))
      end
      if normalized.key?('numplayers')
        normalized['num_players'] = coerce_optional_int(normalized.delete('numplayers'))
      end
      normalized
    end

    def coerce_optional_int(value)
      return nil if value.nil?
      return value if value.is_a?(Integer)
      return value.to_i if value.is_a?(String) && value.match?(/\A-?\d+\z/)

      value
    end

    def deep_freeze(obj)
      case obj
      when Hash
        obj.each_with_object({}) { |(k, v), acc| acc[deep_freeze(k)] = deep_freeze(v) }.freeze
      when Array
        obj.map { |v| deep_freeze(v) }.freeze
      when String
        obj.dup.freeze
      else
        obj
      end
    end
  end
end
