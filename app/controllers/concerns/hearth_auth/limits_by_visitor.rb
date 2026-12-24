module HearthAuth
  # Rate limits that count a visitor rather than an address. One IPv6
  # connection has a whole /64 to pick addresses from, so counting each address
  # would let one person guess passwords for as long as they liked.
  module LimitsByVisitor
    extend ActiveSupport::Concern

    class_methods do
      def rate_limit(by: -> { rate_limit_key }, **options)
        super(by: by, **options)
      end
    end

    private

    def rate_limit_key
      address = IPAddr.new(request.remote_ip.to_s)
      address.ipv6? && !address.ipv4_mapped? ? address.mask(64).to_s : address.to_s
    rescue IPAddr::Error
      request.remote_ip
    end
  end
end
