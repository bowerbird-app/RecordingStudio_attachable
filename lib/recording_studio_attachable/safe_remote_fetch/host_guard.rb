# frozen_string_literal: true

require "resolv"
require_relative "numeric_host"

module RecordingStudioAttachable
  class SafeRemoteFetch
    class HostGuard
      BLOCKED_HOSTS = %w[localhost metadata.google.internal].freeze
      BLOCKED_SUFFIXES = %w[.internal .local .localhost].freeze
      HOST_NOT_ALLOWED = "This remote download host is not allowed."
      IMPORTS_OFF = "Remote imports are turned off."
      HOST_BLOCKED =
        "This remote download host is blocked. Imports cannot use localhost, local names, or cloud metadata endpoints."

      def initialize(allowed_hosts)
        @allowed_hosts = allowed_hosts == :none ? :none : Array(allowed_hosts)
      end

      def validate!(uri)
        require_https!(uri)
        raise Error, HOST_BLOCKED if blocked?(uri.host)
        raise Error, IMPORTS_OFF if imports_off?
        raise Error, HOST_NOT_ALLOWED unless allowed?(uri.host)
      end

      def public_ip(host)
        addresses = addresses_for(host)
        raise Error, "Remote download host could not be resolved" if addresses.empty?
        raise Error, "Remote download host resolves to a private address" if addresses.any? { |address| NumericHost.private?(address) }

        addresses.first
      end

      private

      attr_reader :allowed_hosts

      def require_https!(uri)
        raise Error, "Remote download must use HTTPS" unless uri.is_a?(URI::HTTPS)
        raise Error, "Remote download host is missing" if uri.host.blank?
        raise Error, "Remote download must use port 443" unless uri.port.nil? || uri.port == 443
      end

      def imports_off?
        allowed_hosts == :none
      end

      def allowed?(host)
        return false if imports_off?
        return true if allowed_hosts.blank?

        normalized = host.to_s.downcase
        allowed_hosts.any? { |pattern| host_matches?(normalized, pattern.to_s.downcase) }
      end

      def host_matches?(normalized, allowed)
        return normalized == allowed unless allowed.start_with?("*.")

        suffix = allowed.delete_prefix("*.")
        normalized == suffix || normalized.end_with?(".#{suffix}")
      end

      def blocked?(host)
        name = host.to_s.downcase.delete_suffix(".")
        return true if BLOCKED_HOSTS.include?(name)

        BLOCKED_SUFFIXES.any? { |suffix| name.end_with?(suffix) }
      end

      def addresses_for(host)
        NumericHost.resolve(host)
      rescue Resolv::ResolvError, SocketError
        raise Error, "Remote download host could not be resolved"
      end
    end
  end
end
