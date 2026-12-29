# frozen_string_literal: true

require 'nodo'
require_relative 'errors'

module GameDig
  # Nodo bridge executing vendored `gamedig` (5.x) in a persistent Node.js process.
  # Uses an absolute path to `dist/index.cjs` so it never mutates global
  # `Nodo.modules_root`, `Nodo.logger`, or `ENV['GAMEDIG_MODE']`.
  class Nodo < ::Nodo::Core
    GAMEDIG_MODULE_PATH = File.expand_path('node/node_modules/gamedig/dist/index.cjs', __dir__).freeze
    INSTANCE_MUTEX      = Mutex.new
    private_constant :INSTANCE_MUTEX

    require gamedig: GAMEDIG_MODULE_PATH

    # Thread-safe singleton accessor avoiding cold-start double instantiation.
    #
    # @return [GameDig::Nodo]
    def self.instance
      INSTANCE_MUTEX.synchronize { super }
    end

    # Execute a `gamedig` server query inside Node.js.
    #
    # @return [Hash{String => Object}] raw response hash returned by `node-gamedig`
    # @raise [GameDig::Error] if Node.js / Nodo execution fails
    def self.query(
      type,
      host,
      address = nil,
      port = nil,
      max_retries = nil,
      socket_timeout = nil,
      attempt_timeout = nil,
      given_port_only = nil,
      ip_family = nil,
      debug = nil,
      request_rules = nil,
      request_players = nil,
      request_rules_required = nil,
      request_players_required = nil,
      strip_colors = nil,
      port_cache = nil,
      no_breadth_order = nil,
      check_old_ids = nil
    )
      instance.query(
        type,
        host,
        address,
        port,
        max_retries,
        socket_timeout,
        attempt_timeout,
        given_port_only,
        ip_family,
        debug,
        request_rules,
        request_players,
        request_rules_required,
        request_players_required,
        strip_colors,
        port_cache,
        no_breadth_order,
        check_old_ids
      )
    rescue ::Nodo::Error, SystemCallError => e
      _reraise_error(e)
    end

    # Return the map of supported games exported by vendored `node-gamedig`.
    #
    # @return [Hash{String => Hash{String => Object}}]
    # @raise [GameDig::Error] if Node.js / Nodo execution fails
    def self.games
      instance.games
    rescue ::Nodo::Error, SystemCallError => e
      _reraise_error(e)
    end

    # Return the sorted list of protocol names exported by vendored `node-gamedig`.
    #
    # @return [Array<String>]
    # @raise [GameDig::Error] if Node.js / Nodo execution fails
    def self.protocols
      instance.protocols
    rescue ::Nodo::Error, SystemCallError => e
      _reraise_error(e)
    end

    function :query, <<~JS
      async (type, host, address, port, maxRetries, socketTimeout, attemptTimeout, givenPortOnly, ipFamily, debug, requestRules, requestPlayers, requestRulesRequired, requestPlayersRequired, stripColors, portCache, noBreadthOrder, checkOldIDs) => {
        const queryOptions = { type, host };
        if (address !== null && address !== undefined) queryOptions.address = address;
        if (port !== null && port !== undefined) queryOptions.port = port;
        if (maxRetries !== null && maxRetries !== undefined) queryOptions.maxRetries = maxRetries;
        if (socketTimeout !== null && socketTimeout !== undefined) queryOptions.socketTimeout = socketTimeout;
        if (attemptTimeout !== null && attemptTimeout !== undefined) queryOptions.attemptTimeout = attemptTimeout;
        if (givenPortOnly !== null && givenPortOnly !== undefined) queryOptions.givenPortOnly = givenPortOnly;
        if (ipFamily !== null && ipFamily !== undefined) queryOptions.ipFamily = ipFamily;
        if (debug !== null && debug !== undefined) queryOptions.debug = debug;
        if (requestRules !== null && requestRules !== undefined) queryOptions.requestRules = requestRules;
        if (requestPlayers !== null && requestPlayers !== undefined) queryOptions.requestPlayers = requestPlayers;
        if (requestRulesRequired !== null && requestRulesRequired !== undefined) queryOptions.requestRulesRequired = requestRulesRequired;
        if (requestPlayersRequired !== null && requestPlayersRequired !== undefined) queryOptions.requestPlayersRequired = requestPlayersRequired;
        if (stripColors !== null && stripColors !== undefined) queryOptions.stripColors = stripColors;
        if (portCache !== null && portCache !== undefined) queryOptions.portCache = portCache;
        if (noBreadthOrder !== null && noBreadthOrder !== undefined) queryOptions.noBreadthOrder = noBreadthOrder;
        if (checkOldIDs !== null && checkOldIDs !== undefined) queryOptions.checkOldIDs = checkOldIDs;
        return await gamedig.GameDig.query(queryOptions);
      }
    JS

    function :games, <<~JS
      async () => gamedig.games
    JS

    function :protocols, <<~JS
      async () => Object.keys(gamedig.protocols).sort()
    JS

    class << self
      private

      def _reraise_error(error)
        wrapped = GameDig::Error.new(error.message)
        wrapped.set_backtrace(error.backtrace) if error.backtrace
        raise wrapped
      end
    end

    private

    # Suppress duplicate logging into the host application's global `Nodo.logger`;
    # JS errors are raised directly as `GameDig::Error`.
    def log_exception(_exception)
      nil
    end
  end
end

require_relative '../game_dig'
