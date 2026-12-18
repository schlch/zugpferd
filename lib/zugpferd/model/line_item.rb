require_relative "decimal_attributes"

module Zugpferd
  module Model
    # An invoice line (BG-25).
    class LineItem
      extend DecimalAttributes

      # @return [String] BT-126 Line identifier
      # @return [BigDecimal] BT-129 Invoiced quantity
      # @return [String] BT-130 Unit of measure code
      # @return [BigDecimal] BT-131 Line extension amount
      # @return [String, nil] BT-127 Invoice line note
      # @return [String, nil] BT-128 Invoice line object identifier
      # @return [String, nil] BT-128-1 Invoice line object identifier scheme
      # @return [Date, nil] BT-134 Invoice line period start date
      # @return [Date, nil] BT-135 Invoice line period end date
      # @return [Item, nil] BG-31 Item information
      # @return [Price, nil] BG-29 Price details
      attr_accessor :id, :unit_code, :note, :object_identifier, :object_identifier_scheme, :period_start_date, :period_end_date, :item, :price
      quantity_attr :invoiced_quantity, required: true
      amount_attr :line_extension_amount, required: true

      # @param id [String] BT-126 Line identifier
      # @param invoiced_quantity [String, BigDecimal] BT-129 Quantity
      # @param unit_code [String] BT-130 Unit of measure code
      # @param line_extension_amount [String, BigDecimal] BT-131 Line total
      # @param rest [Hash] additional attributes set via accessors
      def initialize(id:, invoiced_quantity:, unit_code:,
                     line_extension_amount:, **rest)
        @id = id
        self.invoiced_quantity = invoiced_quantity
        @unit_code = unit_code
        self.line_extension_amount = line_extension_amount
        rest.each { |k, v| public_send(:"#{k}=", v) }
      end
    end
  end
end
