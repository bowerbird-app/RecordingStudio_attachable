# frozen_string_literal: true

require "ipaddr"
require "resolv"
require "socket"

module RecordingStudioAttachable
  class SafeRemoteFetch
    class NumericHost
      PRIVATE_NETWORKS = [
        IPAddr.new("0.0.0.0/8"),
        IPAddr.new("10.0.0.0/8"),
        IPAddr.new("100.64.0.0/10"),
        IPAddr.new("127.0.0.0/8"),
        IPAddr.new("169.254.0.0/16"),
        IPAddr.new("172.16.0.0/12"),
        IPAddr.new("192.0.0.0/24"),
        IPAddr.new("192.0.2.0/24"),
        IPAddr.new("192.168.0.0/16"),
        IPAddr.new("198.18.0.0/15"),
        IPAddr.new("198.51.100.0/24"),
        IPAddr.new("203.0.113.0/24"),
        IPAddr.new("224.0.0.0/4"),
        IPAddr.new("240.0.0.0/4"),
        IPAddr.new("::/128"),
        IPAddr.new("::1/128"),
        IPAddr.new("::/96"),
        IPAddr.new("64:ff9b::/96"),
        IPAddr.new("fc00::/7"),
        IPAddr.new("fe80::/10"),
        IPAddr.new("::ffff:0.0.0.0/104"),
        IPAddr.new("::ffff:10.0.0.0/104"),
        IPAddr.new("::ffff:100.64.0.0/106"),
        IPAddr.new("::ffff:127.0.0.0/104"),
        IPAddr.new("::ffff:169.254.0.0/112"),
        IPAddr.new("::ffff:172.16.0.0/108"),
        IPAddr.new("::ffff:192.0.0.0/120"),
        IPAddr.new("::ffff:192.0.2.0/120"),
        IPAddr.new("::ffff:192.168.0.0/112"),
        IPAddr.new("::ffff:198.18.0.0/111"),
        IPAddr.new("::ffff:198.51.100.0/120"),
        IPAddr.new("::ffff:203.0.113.0/120"),
        IPAddr.new("::ffff:224.0.0.0/100"),
        IPAddr.new("::ffff:240.0.0.0/100"),
        IPAddr.new("::ffff:0:0/96"),
        IPAddr.new("100::/64"),
        IPAddr.new("2001::/32"),
        IPAddr.new("2001:db8::/32"),
        IPAddr.new("2002::/16"),
        IPAddr.new("ff00::/8")
      ].freeze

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

      def self.private?(address)
        ip = IPAddr.new(address)
        ips = ip.ipv4_mapped? ? [ip, ip.native] : [ip]
        ips.any? { |candidate| PRIVATE_NETWORKS.any? { |network| network.include?(candidate) } }
      rescue IPAddr::InvalidAddressError
        true
      end
    end
  end
end
