# frozen_string_literal: true

require 'socket'
require 'thread'

# Lightweight mock Quake3 UDP server responding to `getstatus` queries for tests.
# Pass `port: 0` (default) to bind an OS-assigned ephemeral UDP port.
class MockQuake3Server
  attr_reader :port, :running

  GETSTATUS_REQUEST = (+"\xFF\xFF\xFF\xFFgetstatus").force_encoding('ASCII-8BIT').freeze
  STATUSRESPONSE_PREFIX = (+"\xFF\xFF\xFF\xFFstatusResponse\n").force_encoding('ASCII-8BIT').freeze

  def initialize(port: 0)
    @port = port
    @running = false
    @socket = nil
    @thread = nil
    @server_info = {
      'sv_hostname' => '^1Mock ^2Quake3 Server',
      'mapname' => 'q3dm17',
      'g_gametype' => '0',
      'sv_maxclients' => 16,
      'sv_privateClients' => 0,
      'gamename' => 'baseq3',
      'protocol' => 68,
      'version' => 'Q3 1.32c linux-i386'
    }
    @players = [
      { name: 'Player1', score: 25, ping: 50 },
      { name: 'Player2', score: 15, ping: 75 },
      { name: 'Player3', score: 10, ping: 100 }
    ]
  end

  def start
    return if @running

    @socket = UDPSocket.new
    @socket.bind('127.0.0.1', @port)
    @port = @socket.addr[1]
    @running = true

    @thread = Thread.new do
      while @running
        begin
          data, addr = @socket.recvfrom(1024)
          handle_request(data, addr)
        rescue IOError, Errno::EBADF
          break
        rescue StandardError => e
          warn "MockQuake3Server error: #{e.message}" if ENV['DEBUG']
        end
      end
    end

    puts "Mock Quake3 Server started on port #{@port}" if ENV['DEBUG']
  end

  def stop
    return unless @running

    @running = false
    @socket&.close
    @thread&.join(1)
    puts 'Mock Quake3 Server stopped' if ENV['DEBUG']
  end

  def set_server_info(info)
    @server_info.merge!(info)
  end

  def set_players(players)
    @players = players
  end

  private

  def handle_request(data, addr)
    return unless data.b.start_with?(GETSTATUS_REQUEST)

    @socket.send(build_status_response, 0, addr[3], addr[1])
  end

  def build_status_response
    parts = [STATUSRESPONSE_PREFIX]
    @server_info.each { |key, value| parts << "\\#{key}\\#{value}" }
    parts << "\n"
    @players.each { |player| parts << "#{player[:score]} #{player[:ping]} \"#{player[:name]}\"\n" }
    parts.join.b
  end
end

def with_mock_quake3_server(port: 0, server_info: nil, players: nil)
  server = MockQuake3Server.new(port: port)
  server.set_server_info(server_info) if server_info
  server.set_players(players) if players
  server.start
  begin
    yield server
  ensure
    server.stop
  end
end
