# frozen_string_literal: true

module GameDig
  # Environment helpers for locating `gamedig` and `node` executables.
  class Helper
    # Check whether a global `gamedig` CLI executable is installed on `PATH`.
    #
    # @return [Boolean] `true` if `gamedig` is executable on `PATH`
    #
    # @example
    #   GameDig::Helper.cli_installed? # => false
    def self.cli_installed?
      !which('gamedig').nil?
    end

    # Absolute path to the vendored `gamedig` CLI entrypoint bundled with this gem.
    #
    # @return [String] path to `node_modules/gamedig/bin/gamedig.js`
    def self.vendored_cli_path
      File.expand_path('node/node_modules/gamedig/bin/gamedig.js', __dir__)
    end

    # Resolve the CLI command vector to execute in `cli` mode.
    # Prefers a global `gamedig` binary on `PATH`, otherwise falls back to
    # `node` running the vendored `gamedig` CLI script.
    #
    # @return [Array<String>, nil] executable command prefix or `nil` if unavailable
    def self.resolve_cli_command
      global_bin = which('gamedig')
      return [global_bin] if global_bin

      node_bin = which('node')
      return [node_bin, vendored_cli_path] if node_bin && File.file?(vendored_cli_path)

      nil
    end

    # Search `PATH` for an executable matching `cmd`.
    #
    # @param cmd [String] executable base name
    # @return [String, nil] full executable path or `nil` if not found
    def self.which(cmd)
      path_env = ENV['PATH']
      return nil if path_env.nil? || path_env.empty?

      extensions = if Gem.win_platform?
                     raw = ENV['PATHEXT']
                     raw = '.EXE;.BAT;.CMD' if raw.nil? || raw.empty?
                     raw.split(';').reject(&:empty?)
                   else
                     ['']
                   end

      path_env.split(File::PATH_SEPARATOR).each do |dir|
        next if dir.empty?

        extensions.each do |ext|
          exe = File.join(dir, "#{cmd}#{ext}")
          return exe if File.file?(exe) && File.executable?(exe)
        end
      end

      nil
    end
  end
end
