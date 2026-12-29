# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'set'
require 'game_dig/query_result'

RSpec.describe GameDig::QueryResult do
  let(:sample_hash) do
    {
      'name' => 'Test Server',
      'map' => 'q3dm17',
      'password' => false,
      'num_players' => 3,
      'max_players' => 16,
      'players' => [{ 'name' => 'Alice', 'raw' => {} }],
      'bots' => [],
      'connect' => '127.0.0.1:27960',
      'ping' => 12,
      'query_port' => 27_960,
      'version' => '1.32c',
      'raw' => { 'protocol' => 68 }
    }
  end

  describe 'attributes and defaults' do
    it 'defaults players, bots, and raw to empty collections and debug to nil' do
      result = described_class.new('name' => 'Minimal')

      expect(result.name).to eq('Minimal')
      expect(result.players).to eq([])
      expect(result.bots).to eq([])
      expect(result.raw).to eq({})
      expect(result.debug).to be_nil
    end

    it 'omits debug from to_h when nil and includes it when set (even empty string)' do
      plain = described_class.new(sample_hash)
      expect(plain.to_h).not_to have_key('debug')

      with_debug = described_class.new(sample_hash.merge('debug' => 'Q#0 Starting'))
      expect(with_debug.debug).to eq('Q#0 Starting')
      expect(with_debug.to_h['debug']).to eq('Q#0 Starting')

      empty_debug = described_class.new(sample_hash.merge('debug' => ''))
      expect(empty_debug.to_h).to have_key('debug')
    end

    it 'does not share top-level mutable players/bots/raw containers with input hash or to_h' do
      result = described_class.new(sample_hash)
      result.to_h['players'] << { 'name' => 'Bob' }
      expect(result.players.size).to eq(1)
      expect(sample_hash['players'].size).to eq(1)
    end
  end

  describe '#to_json' do
    it 'serializes standalone, pretty, and inside JSON.generate arrays' do
      result = described_class.new(sample_hash)

      expect(JSON.parse(result.to_json)).to eq(sample_hash)
      expect(JSON.parse(JSON.pretty_generate(result))).to eq(sample_hash)
      expect(JSON.parse(JSON.generate([result]))).to eq([sample_hash])
    end
  end

  describe '#==, #eql?, and #hash' do
    it 'supports Set/Hash equality, is symmetric for subclasses, and keeps eql? consistent with hash for int vs float' do
      subclass = Class.new(described_class)
      a = described_class.new(sample_hash)
      b = described_class.new(sample_hash)
      c = described_class.new(sample_hash.merge('map' => 'q3dm1'))
      f = described_class.new(sample_hash.merge('ping' => 12.0))
      sub = subclass.new(sample_hash)

      expect(a).to eq(b)
      expect(a).to eql(b)
      expect(a.hash).to eq(b.hash)
      expect(Set[a, b, c].size).to eq(2)
      expect({ a => :ok }[b]).to eq(:ok)
      expect(a).to eq(f)
      expect(a.eql?(f)).to be(false)
      expect(Set[a, f].size).to eq(2)
      expect(a).not_to eq(c)
      expect(a).not_to eq(sub)
      expect(sub).not_to eq(a)
      expect(a.eql?(sub)).to be(false)
    end
  end

  describe '#to_s' do
    it 'formats a concise summary with fallbacks for nil and empty string values' do
      expect(described_class.new(sample_hash).to_s).to eq('Test Server (3/16) [127.0.0.1:27960]')
      expect(described_class.new({}).to_s).to eq('Unknown (0/0) [n/a]')
      expect(described_class.new('name' => '', 'connect' => '').to_s).to eq('Unknown (0/0) [n/a]')
    end
  end
end
