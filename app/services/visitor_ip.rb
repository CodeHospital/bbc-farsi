require "ipaddr"

# The visitor's address, used only to limit abuse. Behind Cloudflare the app
# sees Cloudflare's address, so CF-Connecting-IP is used — but only when the
# request really came from Cloudflare, since anyone else can fake that header.
module VisitorIp
  # https://www.cloudflare.com/ips/
  CLOUDFLARE_RANGES = %w[
    173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18
    108.162.192.0/18 190.93.240.0/20 188.114.96.0/20 197.234.240.0/22 198.41.128.0/17
    162.158.0.0/15 104.16.0.0/13 104.24.0.0/14 172.64.0.0/13 131.0.72.0/22
    2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32 2405:8100::/32
    2a06:98c0::/29 2c0f:f248::/32
  ].map { |range| IPAddr.new(range) }.freeze

  module_function

  # One IPv6 customer owns a whole /64, so that is the unit for limits.
  def for(request)
    address = parse(request.remote_ip)
    if address && CLOUDFLARE_RANGES.any? { |range| range.include?(address) }
      address = parse(request.headers["CF-Connecting-IP"]) || address
    end
    return "unknown" unless address

    address = address.native
    (address.ipv6? ? address.mask(64) : address).to_s
  end

  def parse(text)
    IPAddr.new(text.to_s.strip)
  rescue IPAddr::Error
    nil
  end
end
