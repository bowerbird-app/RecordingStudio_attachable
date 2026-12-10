# frozen_string_literal: true

require "resolv"
require "socket"

module RecordingStudioAttachable
  class SafeRemoteFetch
    class NumericHost
      def self.resolve(host)
        name = host.to_s
        name = name[1...-1] if name.start_with?("[") && name.end_with?("]")
        numeric = numeric_addresses(name)
        numeric.any? ? numeric : Resolv.getaddresses(name)
      end

      def self.numeric_addresses(name)
        Addrinfo.getaddrinfo(name, nil, nil, :STREAM, nil, Socket::AI_NUMERICHOST).map(&:ip_address)
      rescue SocketError
        []
      end

      def self.candidates(ip)
        ip.ipv4_mapped? ? [ip, ip.native] : [ip]
      end
    end
  end
end
