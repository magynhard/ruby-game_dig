# frozen_string_literal: true

require 'json'

module GameDig
  # Typed container for a normalized GameDig server query response.
  #
  # @example Inspect a query result
  #   result = GameDig.query(type: 'q3a', host: '127.0.0.1', port: 27960)
  #   puts "#{result.name}: #{result.num_players}/#{result.max_players}"
  #   puts result.to_json
  class QueryResult
    attr_accessor :name, :map, :password, :num_players, :max_players, :players, :bots,
                  :connect, :ping, :query_port, :version, :raw, :debug

    # @param hash [Hash{String => Object}] normalized server response hash
    def initialize(hash)
      @name        = hash['name']
      @map         = hash['map']
      @password    = hash['password']
      @num_players = hash['num_players']
      @max_players = hash['max_players']
      @players     = (hash['players'] || []).dup
      @bots        = (hash['bots'] || []).dup
      @connect     = hash['connect']
      @ping        = hash['ping']
      @query_port  = hash['query_port']
      @version     = hash['version']
      @raw         = (hash['raw'] || {}).dup
      @debug       = hash['debug']
    end

    # Convert back into a plain String-keyed Hash.
    # Includes `'debug'` only when {#debug} is non-nil.
    #
    # @return [Hash{String => Object}]
    def to_h
      data = {
        'name' => @name,
        'map' => @map,
        'password' => @password,
        'num_players' => @num_players,
        'max_players' => @max_players,
        'players' => @players.dup,
        'bots' => @bots.dup,
        'connect' => @connect,
        'ping' => @ping,
        'query_port' => @query_port,
        'version' => @version,
        'raw' => @raw.dup
      }
      data['debug'] = @debug unless @debug.nil?
      data
    end

    # Serialize the result hash to JSON, forwarding optional `JSON` generator args.
    #
    # @return [String]
    def to_json(*args)
      to_h.to_json(*args)
    end

    # @param other [Object] object to compare with
    # @return [Boolean] `true` when both are instances of the exact same class with equal hashes
    def ==(other)
      other.instance_of?(self.class) && to_h == other.to_h
    end

    # Strict equality matching {#hash} semantics (e.g. `12` and `12.0` are distinct).
    #
    # @param other [Object] object to compare with
    # @return [Boolean]
    def eql?(other)
      other.instance_of?(self.class) && to_h.eql?(other.to_h)
    end

    # @return [Integer] hash code consistent with {#eql?}
    def hash
      [self.class, to_h].hash
    end

    # @return [String] concise human-readable server status summary
    def to_s
      display_name = (@name.nil? || @name.empty?) ? 'Unknown' : @name
      display_connect = (@connect.nil? || @connect.empty?) ? 'n/a' : @connect
      "#{display_name} (#{@num_players || 0}/#{@max_players || 0}) [#{display_connect}]"
    end
  end
end
