# frozen_string_literal: true

require 'spec_helper'
require 'rbconfig'
require 'tmpdir'
require_relative 'mock/quake3_server'

RSpec.describe GameDig do
  around do |example|
    original = ENV['GAMEDIG_MODE']
    ENV.delete('GAMEDIG_MODE')
    example.run
  ensure
    if original.nil?
      ENV.delete('GAMEDIG_MODE')
    else
      ENV['GAMEDIG_MODE'] = original
    end
  end

  describe 'metadata, mode, isolation, and encapsulation' do
    it 'exposes version 0.3.0 and defaults mode to nodo without mutating ENV' do
      expect(GameDig::VERSION).to eq('0.3.0')
      expect(ENV['GAMEDIG_MODE']).to be_nil
      expect(described_class.mode).to eq('nodo')
      expect(ENV['GAMEDIG_MODE']).to be_nil

      ENV['GAMEDIG_MODE'] = ''
      expect(described_class.mode).to eq('nodo')

      ENV['GAMEDIG_MODE'] = 'cli'
      expect(described_class.mode).to eq('cli')
    end

    it 'does not mutate global Nodo.modules_root or Nodo.logger' do
      expect(Nodo.modules_root).to eq('./node_modules')
      expect(Nodo.logger).not_to be_nil
    end

    it 'keeps internal helper methods genuinely private' do
      expect(described_class.methods(false)).not_to include(
        :perform_cli_query, :perform_nodo_query, :parse_cli_output,
        :split_cli_debug_output, :normalize_response, :coerce_optional_int,
        :validate_query_args!, :validate_target_string!, :deep_freeze
      )
      expect(GameDig::Nodo.methods(false)).not_to include(:_reraise_error)
    end

    it 'keeps legacy require game_dig/nodo working in a fresh subprocess without overwriting ENV' do
      stdout, stderr, status = Open3.capture3(
        { 'GAMEDIG_MODE' => 'cli' },
        RbConfig.ruby, '-Ilib', '-rgame_dig/nodo', '-e',
        'print [GameDig::VERSION, GameDig.mode, ENV["GAMEDIG_MODE"]].inspect'
      )

      expect(status.success?).to be(true), stderr
      expect(stdout).to eq('["0.3.0", "cli", "cli"]')
    end
  end

  describe '.games and .protocols' do
    it 'returns deeply frozen games hash and frozen sorted protocols list' do
      games = described_class.games
      protocols = described_class.protocols

      expect(games).to be_a(Hash)
      expect(games).to be_frozen
      expect(games.size).to be > 300
      expect(games).to include('q3a', 'minecraft')
      expect(games['q3a']['name']).to eq('Quake 3: Arena')
      expect(games['q3a']).to be_frozen

      expect(protocols).to be_an(Array)
      expect(protocols).to be_frozen
      expect(protocols).to eq(protocols.sort)
      expect(protocols).to include('quake3', 'valve')
    end
  end

  describe '.query (nodo default mode)' do
    it 'queries mock Quake3 server using default nodo mode with snake_case attributes' do
      with_mock_quake3_server(port: 0) do |server|
        result = described_class.query(type: 'q3a', host: '127.0.0.1', port: server.port)

        expect(result).to be_a(GameDig::QueryResult)
        expect(result.name).to eq('Mock Quake3 Server')
        expect(result.map).to eq('q3dm17')
        expect(result.num_players).to eq(3)
        expect(result.max_players).to eq(16)
        expect(result.query_port).to eq(server.port)
        expect(result.players.length).to eq(3)
        expect(result).not_to respond_to(:queryPort)
        expect(result).not_to respond_to(:numplayers)
        expect(result).not_to respond_to(:maxplayers)
      end
    end

    it 'forwards address: (overriding host DNS) and strip_colors: false' do
      with_mock_quake3_server(port: 0) do |server|
        result = described_class.query(
          type: 'q3a',
          host: 'ignored.invalid',
          address: '127.0.0.1',
          port: server.port,
          strip_colors: false,
          mode: :nodo
        )

        expect(result.name).to include('^1Mock')
        expect(result.query_port).to eq(server.port)
      end
    end

    it 'works regardless of current working directory' do
      with_mock_quake3_server(port: 0) do |server|
        result = Dir.chdir(Dir.tmpdir) do
          described_class.query(type: 'q3a', host: '127.0.0.1', port: server.port)
        end
        expect(result.map).to eq('q3dm17')
      end
    end

    it 'raises GameDig::Error when host is unreachable in nodo mode' do
      expect do
        described_class.query(
          type: 'q3a',
          host: '127.0.0.1',
          port: 1,
          socket_timeout: 150,
          attempt_timeout: 400
        )
      end.to raise_error(GameDig::Error)
    end
  end

  describe '.query (cli mode via vendored bin/gamedig.js)' do
    it 'queries mock Quake3 server with mode: :cli and captures debug output when debug: true' do
      with_mock_quake3_server(port: 0) do |server|
        result = described_class.query(type: 'q3a', host: '127.0.0.1', port: server.port, mode: :cli)
        expect(result.name).to eq('Mock Quake3 Server')
        expect(result.query_port).to eq(server.port)
        expect(result.num_players).to eq(3)
        expect(result.max_players).to eq(16)
        expect(result.debug).to be_nil

        debug_result = described_class.query(type: 'q3a', host: '127.0.0.1', port: server.port, mode: :cli, debug: true)
        expect(debug_result.name).to eq('Mock Quake3 Server')
        expect(debug_result.debug).to include('Query was successful')
        expect(debug_result.to_h).to have_key('debug')
      end
    end

    it 'handles multi-attempt Q#1 debug markers and literal marker text inside JSON server name' do
      ok_status = instance_double(Process::Status, success?: true, exitstatus: 0, termsig: nil)
      multi_output = "Q#0 Starting\nQ#1 Query was successful\n{\"name\":\"Fake Q#0 Query was successful server\",\"numplayers\":0,\"maxplayers\":8}\n"

      allow(GameDig::Helper).to receive(:resolve_cli_command).and_return(['/usr/bin/node', '/tmp/gamedig.js'])
      allow(Open3).to receive(:capture3).and_return([multi_output, '', ok_status])

      result = described_class.query(type: 'q3a', host: '127.0.0.1', mode: :cli, debug: true)
      expect(result.name).to eq('Fake Q#0 Query was successful server')
      expect(result.debug).to include('Q#1 Query was successful')
    end

    it 'raises GameDig::Error on non-zero CLI exit status even if stdout looks like JSON' do
      fail_status = instance_double(Process::Status, success?: false, exitstatus: 2, termsig: nil)
      sig_status = instance_double(Process::Status, success?: false, exitstatus: nil, termsig: 9)

      allow(GameDig::Helper).to receive(:resolve_cli_command).and_return(['/usr/bin/node', '/tmp/gamedig.js'])
      allow(Open3).to receive(:capture3).and_return(['{"name":"Partial"}', 'fatal stderr', fail_status])
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', mode: :cli) }
        .to raise_error(GameDig::Error, /fatal stderr/)

      allow(Open3).to receive(:capture3).and_return(['', '', sig_status])
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', mode: :cli) }
        .to raise_error(GameDig::Error, /signal 9/)
    end

    it 'raises GameDig::Error cleanly on failing CLI debug query (no NoMethodError/JSON::ParserError)' do
      expect do
        described_class.query(
          type: 'q3a',
          host: '127.0.0.1',
          port: 1,
          socket_timeout: 150,
          attempt_timeout: 400,
          mode: :cli,
          debug: true
        )
      end.to raise_error(GameDig::Error)
    end

    it 'uses --key=value for string targets, --no-* for false booleans, and Open3 array invocation' do
      captured_cmd = nil
      ok_status = instance_double(Process::Status, success?: true, exitstatus: 0, termsig: nil)
      fake_json = '{"name":"Safe","map":"m","numplayers":1,"maxplayers":8,"queryPort":27960,"players":[],"bots":[],"raw":{}}'

      allow(GameDig::Helper).to receive(:resolve_cli_command).and_return(['/usr/bin/node', '/tmp/gamedig.js'])
      allow(Open3).to receive(:capture3) do |*cmd|
        captured_cmd = cmd
        [fake_json, '', ok_status]
      end

      described_class.query(
        type: 'q3a',
        host: '::1; rm -rf /',
        address: '127.0.0.1',
        port: 27_960,
        request_players: false,
        strip_colors: false,
        port_cache: false,
        given_port_only: true,
        mode: :cli
      )

      expect(captured_cmd).to eq([
                                   '/usr/bin/node', '/tmp/gamedig.js',
                                   '--type=q3a',
                                   '--host=::1; rm -rf /',
                                   '--address=127.0.0.1',
                                   '--port', '27960',
                                   '--givenPortOnly',
                                   '--no-requestPlayers',
                                   '--no-stripColors',
                                   '--no-portCache'
                                 ])
    end

    it 'raises GameDig::CliNotFound (< GameDig::Error) when no CLI or node binary is available or ENOENT occurs' do
      allow(GameDig::Helper).to receive(:resolve_cli_command).and_return(nil)
      expect do
        described_class.query(type: 'q3a', host: '127.0.0.1', mode: :cli)
      end.to raise_error(GameDig::CliNotFound)
      expect(GameDig::CliNotFound.ancestors).to include(GameDig::Error)

      allow(GameDig::Helper).to receive(:resolve_cli_command).and_return(['/bad/gamedig'])
      allow(Open3).to receive(:capture3).and_raise(Errno::ENOENT, 'No such file')
      expect do
        described_class.query(type: 'q3a', host: '127.0.0.1', mode: :cli)
      end.to raise_error(GameDig::CliNotFound, %r{/bad/gamedig})
    end

    it 'respects ENV["GAMEDIG_MODE"] = "cli"' do
      with_mock_quake3_server(port: 0) do |server|
        ENV['GAMEDIG_MODE'] = 'cli'
        result = described_class.query(type: 'q3a', host: '127.0.0.1', port: server.port)
        expect(result.name).to eq('Mock Quake3 Server')
      end
    end
  end

  describe 'validation, normalize_response, and Helper.which' do
    it 'raises InvalidModeError for unsupported modes' do
      ENV['GAMEDIG_MODE'] = 'unsupported'
      expect do
        described_class.query(type: 'q3a', host: '127.0.0.1')
      end.to raise_error(GameDig::InvalidModeError, /unsupported/)

      expect do
        described_class.query(type: 'q3a', host: '127.0.0.1', mode: :bogus)
      end.to raise_error(GameDig::InvalidModeError, /bogus/)
    end

    it 'validates strings (no leading -, NUL, newlines), port, retries, timeouts, ip_family, and strict booleans' do
      truthy_obj = Object.new
      def truthy_obj.==(other); true; end

      expect { described_class.query(type: '', host: '127.0.0.1') }.to raise_error(ArgumentError)
      expect { described_class.query(type: '--debug', host: '127.0.0.1') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '  ') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '--debug') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: "127.0.0.1\0bad") }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: "127.0.0.1\n") }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', address: '') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', address: '--port') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', port: 0) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', port: 70_000) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', max_retries: -1) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', socket_timeout: 0) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', attempt_timeout: Float::NAN) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', ip_family: 5) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', ip_family: 4.0) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', ip_family: Rational(4)) }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', debug: 'yes') }.to raise_error(ArgumentError)
      expect { described_class.query(type: 'q3a', host: '127.0.0.1', debug: truthy_obj) }.to raise_error(ArgumentError)
    end

    it 'normalizes integer strings without coercing nil or non-numeric strings to 0' do
      raw = { 'name' => 'Counts', 'numplayers' => '5', 'maxplayers' => nil, 'queryPort' => '27960' }
      normalized = described_class.send(:normalize_response, raw)

      expect(normalized['num_players']).to eq(5)
      expect(normalized['max_players']).to be_nil
      expect(normalized['query_port']).to eq(27_960)
      expect(raw).to have_key('numplayers')

      non_num = described_class.send(:normalize_response, { 'numplayers' => 'abc' })
      expect(non_num['num_players']).to eq('abc')
    end

    it 'handles nil/empty PATH and directories safely in Helper.which' do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with('PATH').and_return(nil)
      expect(GameDig::Helper.which('node')).to be_nil

      Dir.mktmpdir do |dir|
        Dir.mkdir(File.join(dir, 'gamedig'))
        allow(ENV).to receive(:[]).with('PATH').and_return(dir)
        expect(GameDig::Helper.which('gamedig')).to be_nil
        expect(GameDig::Helper.cli_installed?).to be(false)
      end
    end
  end
end
