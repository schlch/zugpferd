require "bigdecimal"

module Zugpferd
  # Converts model values into the text of XML elements for the writers.
  module ValueFormatter
    private

    # Like {#format_decimal}, for an amount. A writer with +strict: true+
    # raises for one with more decimals than an amount may have, such as an
    # unrounded 10.005.
    #
    # @param business_term [String] the business term, for the error message
    # @raise [InvalidValueError] in strict mode, if +value+ is no decimal or
    #   has more than {Model::DecimalAttributes::AMOUNT_DECIMALS} decimals
    def format_amount(value, business_term)
      text = format_decimal(value)
      return text unless @strict

      decimals = Model::DecimalAttributes::AMOUNT_DECIMALS
      decimal = begin
        BigDecimal(text)
      rescue ArgumentError
        nil
      end
      return text if decimal && decimal == decimal.round(decimals)

      raise InvalidValueError.new(business_term, text, "amount of at most #{decimals} decimals")
    end

    # The business term of an amount of a document level allowance or charge
    def allowance_charge_term(allowance_charge, amount)
      terms = allowance_charge.charge? ? Model::AllowanceCharge::CHARGE_TERMS : Model::AllowanceCharge::ALLOWANCE_TERMS
      terms.fetch(amount)
    end

    # Writes a BigDecimal or a Float in plain notation without trailing zeros,
    # e.g. 100.50 as "100.5", 100.00 as "100" and 1.0e-05 as "0.00001". Other
    # values are written with +to_s+.
    #
    # @raise [ArgumentError] if the value is NaN or infinite
    def format_decimal(value)
      decimal = case value
                when BigDecimal then value
                # 15 digits as in Model::DecimalAttributes.coerce
                when Float then value.finite? ? BigDecimal(value, Float::DIG) : value
                else return value.to_s
                end
      raise ArgumentError, "Cannot write #{value} as a decimal" unless decimal.finite?

      decimal.to_s("F").sub(/\.?0+$/, "")
    end
  end
end
