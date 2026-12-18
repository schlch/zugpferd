require_relative "decimal_attributes"

module Zugpferd
  module Model
    # Price details (BG-29).
    class Price
      extend DecimalAttributes

      # @return [BigDecimal] BT-146 Item net price
      # @return [BigDecimal, nil] BT-149 Item price base quantity
      # @return [String, nil] BT-150 Item price base quantity unit of measure code
      attr_accessor :base_quantity_unit_code
      price_attr :amount, required: true
      quantity_attr :base_quantity

      # @param amount [String, BigDecimal] BT-146 Item net price
      # @param rest [Hash] additional attributes set via accessors
      def initialize(amount:, **rest)
        self.amount = amount
        rest.each { |k, v| public_send(:"#{k}=", v) }
      end
    end
  end
end
