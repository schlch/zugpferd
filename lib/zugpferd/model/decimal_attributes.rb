require "bigdecimal"

module Zugpferd
  module Model
    # Class macros for the four decimal data types of EN 16931-1, 6.5. Each
    # business term has one of them:
    #
    # - amount (Amount): money in the document currency, e.g. BT-131, BT-117
    #   or a total. At most {AMOUNT_DECIMALS} decimals (BR-DEC-01 to BR-DEC-28)
    # - price (Unit Price Amount): money per unit, BT-146
    # - percentage (Percentage): a VAT rate or the percentage of an allowance
    #   or charge, e.g. BT-119, BT-94
    # - quantity (Quantity): a number of units, BT-129 and BT-149
    #
    # No business rule limits the decimals of the last three, and the models
    # and writers do not either. Factur-X 1.10, 7.1.5 names four decimals as
    # the most for a quantity, which no rule of its Schematron checks.
    #
    # @example
    #   class LineItem
    #     extend DecimalAttributes
    #     quantity_attr :invoiced_quantity, required: true
    #     amount_attr :line_extension_amount, required: true
    #   end
    #   LineItem.decimal_kinds # => { invoiced_quantity: :quantity, line_extension_amount: :amount }
    #
    # Each macro defines a reader and a writer per name. The writer converts
    # an Integer, a Float or a String to a BigDecimal, so that a model holds
    # no other numbers, and raises where a wrong value is assigned. Any other
    # object is taken by its +to_s+, e.g. a value object around a decimal.
    #
    # A Float is taken with its first 15 significant digits (Float::DIG), the
    # ones it is exact to, so that 0.1 + 0.2 is 0.3 and not
    # 0.30000000000000004. One that needs more is rounded to them without an
    # error: 99999999999999.99 becomes 100000000000000. Such a number belongs
    # in a String or a BigDecimal, of which every digit is kept.
    #
    # No decimals are rounded off: a model also holds what a reader finds in a
    # document, and a writer with +strict: true+ refuses an amount with too
    # many decimals.
    module DecimalAttributes
      # Most decimals of an amount
      AMOUNT_DECIMALS = 2

      # A decimal as a String: digits with a point, as "10.50", ".5" or "1.",
      # also with an exponent as Float#to_s writes it ("1.0e-05"), and with
      # whitespace around it
      DECIMAL_TEXT = /\A\s*(?<sign>[+-]?)(?=\.?[0-9])(?<integer>[0-9]*)(?:\.(?<fraction>[0-9]*))?(?:[eE](?<exponent>[+-]?[0-9]+))?\s*\z/

      # @param names [Array<Symbol>]
      # @param required [Boolean] whether the writer raises for +nil+
      def amount_attr(*names, required: false)
        define_decimal_attributes(:amount, names, required)
      end

      # (see #amount_attr)
      def price_attr(*names, required: false)
        define_decimal_attributes(:price, names, required)
      end

      # (see #amount_attr)
      def percentage_attr(*names, required: false)
        define_decimal_attributes(:percentage, names, required)
      end

      # (see #amount_attr)
      def quantity_attr(*names, required: false)
        define_decimal_attributes(:quantity, names, required)
      end

      # @return [Hash{Symbol => Symbol}] the kind of each decimal attribute:
      #   :amount, :price, :percentage or :quantity
      def decimal_kinds
        @decimal_kinds ||= {}
      end

      # @param name [Symbol] the attribute, for the error message
      # @param value [BigDecimal, Integer, Float, String, #to_s, nil]
      # @param required [Boolean] whether +nil+ raises
      # @return [BigDecimal, nil] +nil+ for +nil+
      # @raise [ArgumentError] if +value+ is no finite decimal
      def self.coerce(name, value, required: false)
        return nil if value.nil? && !required

        decimal = begin
          case value
          when BigDecimal then value
          when Integer then BigDecimal(value)
          when Float then BigDecimal(value, Float::DIG)
          else parse(value.to_s)
          end
        rescue ArgumentError, FloatDomainError, EncodingError
          nil
        end
        return decimal if decimal&.finite?

        raise ArgumentError, "#{name} must be a decimal, got #{value.inspect}"
      end

      # Kernel#BigDecimal alone reads more than a decimal: "1_000" as 1000,
      # "1d2" as 100 and a UTF-16 "1.5" as 1
      #
      # @return [BigDecimal, nil] +nil+ if +text+ is no decimal
      def self.parse(text)
        match = DECIMAL_TEXT.match(text)
        return nil unless match

        integer = match[:integer].empty? ? "0" : match[:integer]
        fraction = match[:fraction].to_s.empty? ? "0" : match[:fraction]
        BigDecimal("#{match[:sign]}#{integer}.#{fraction}e#{match[:exponent] || 0}")
      end
      private_class_method :parse

      private

      def define_decimal_attributes(kind, names, required)
        attr_reader(*names)

        names.each do |name|
          decimal_kinds[name] = kind
          define_method(:"#{name}=") do |value|
            instance_variable_set(:"@#{name}", DecimalAttributes.coerce(name, value, required: required))
          end
        end
      end
    end
  end
end
