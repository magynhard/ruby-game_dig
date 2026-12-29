# frozen_string_literal: true

module GameDig
  # Base error class for errors raised by {GameDig}.
  class Error < StandardError
  end

  # Raised in CLI mode when neither a global `gamedig` binary nor Node.js with
  # the vendored `gamedig` script is available on `PATH`.
  class CliNotFound < Error
  end

  # Raised when an unsupported execution mode is requested via `mode:` or `ENV['GAMEDIG_MODE']`.
  class InvalidModeError < Error
  end
end
