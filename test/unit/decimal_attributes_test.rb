require "test_helper"
require "delegate"

class DecimalAttributesTest < Minitest::Test
  include Zugpferd::Model

  def test_converts_what_the_constructor_gets
    line = LineItem.new(id: "1", invoiced_quantity: 2, unit_code: "C62", line_extension_amount: "10.50")

    assert_equal BigDecimal("2"), line.invoiced_quantity
    assert_equal BigDecimal("10.5"), line.line_extension_amount
    assert_instance_of BigDecimal, line.invoiced_quantity
  end

  def test_converts_what_a_writer_gets
    totals = MonetaryTotals.new(line_extension_amount: 10, tax_exclusive_amount: 10, tax_inclusive_amount: 10, payable_amount: 10)
    totals.prepaid_amount = "2.50"
    totals.payable_amount = 7.5

    assert_equal BigDecimal("2.5"), totals.prepaid_amount
    assert_instance_of BigDecimal, totals.payable_amount
  end

  # A Float is exact to 15 digits, the rest is noise
  def test_takes_a_float_without_its_noise
    { 0.1 + 0.2 => "0.3", 1.1 * 3 => "3.3", 19.99 => "19.99", 1.0e-05 => "0.00001", 8.10125 => "8.10125" }.each do |float, decimal|
      assert_equal BigDecimal(decimal), Price.new(amount: float).amount
    end
  end

  def test_keeps_the_decimals_of_a_string_or_big_decimal
    assert_equal BigDecimal("10.005"), Price.new(amount: "10.005").amount
    assert_equal BigDecimal("0.30000000000000004"), Price.new(amount: BigDecimal("0.30000000000000004")).amount
  end

  def test_reads_a_string_as_a_plain_decimal
    { " 1.5\n" => "1.5", "+1.5" => "1.5", "-.5" => "-0.5", "1." => "1", "1.0e-05" => "0.00001", "1E3" => "1000" }.each do |text, decimal|
      assert_equal BigDecimal(decimal), Price.new(amount: text).amount, text.inspect
    end
  end

  # As before the models converted: BigDecimal(value.to_s)
  def test_takes_any_other_object_by_its_to_s
    wrapped = SimpleDelegator.new(BigDecimal("1.50"))
    money = Class.new { def to_s = "10.50" }.new

    assert_equal BigDecimal("1.5"), Price.new(amount: wrapped).amount
    assert_instance_of BigDecimal, Price.new(amount: wrapped).amount
    assert_equal BigDecimal("10.5"), Price.new(amount: money).amount
  end

  def test_optional_attribute_takes_nil
    price = Price.new(amount: 1, base_quantity: 10)
    price.base_quantity = nil

    assert_nil price.base_quantity
    assert_nil Item.new(name: "x").tax_percent
  end

  def test_required_attribute_raises_for_nil
    error = assert_raises(ArgumentError) { Price.new(amount: nil) }
    assert_equal "amount must be a decimal, got nil", error.message

    assert_raises(ArgumentError) { Price.new(amount: 1).amount = nil }
  end

  def test_raises_for_a_value_that_is_no_decimal
    ["ten", "", "1,5", "1e", "1_000", "1d2", "0x1A", ".", "1.5".encode("UTF-16LE"), "1.5\xFF", :ten, Float::NAN, Float::INFINITY, BigDecimal("NaN"), 1r / 3, Object.new, true].each do |value|
      error = assert_raises(ArgumentError, value.inspect) { Price.new(amount: value) }
      assert_match(/\Aamount must be a decimal, got /, error.message)
    end
  end

  KINDS = {
    LineItem => { invoiced_quantity: :quantity, line_extension_amount: :amount },
    Price => { amount: :price, base_quantity: :quantity },
    Item => { tax_percent: :percentage },
    MonetaryTotals => {
      line_extension_amount: :amount, tax_exclusive_amount: :amount, tax_inclusive_amount: :amount,
      payable_amount: :amount, prepaid_amount: :amount, payable_rounding_amount: :amount,
      allowance_total_amount: :amount, charge_total_amount: :amount,
    },
    TaxBreakdown => { tax_amount: :amount, tax_amount_in_tax_currency: :amount },
    TaxSubtotal => { taxable_amount: :amount, tax_amount: :amount, percent: :percentage },
    AllowanceCharge => { amount: :amount, base_amount: :amount, multiplier_factor: :percentage, tax_percent: :percentage },
  }.freeze

  def test_each_decimal_of_the_models_has_its_kind
    KINDS.each { |model, kinds| assert_equal kinds, model.decimal_kinds, model.name }
  end

  def test_every_decimal_of_the_models_is_converted
    assert_equal KINDS.keys, models.map(&:class)
    models.each do |model|
      model.class.decimal_kinds.each_key do |attribute|
        model.public_send(:"#{attribute}=", 1.5)

        assert_equal BigDecimal("1.5"), model.public_send(attribute), "#{model.class}##{attribute}"
        assert_instance_of BigDecimal, model.public_send(attribute)
      end
    end
  end

  # Until 0.14 a writer kept what it got: "abc" as prepaid amount went into
  # the XML as it was
  def test_every_decimal_of_the_models_raises_for_a_value_that_is_no_decimal
    models.each do |model|
      model.class.decimal_kinds.each_key do |attribute|
        before = model.public_send(attribute)

        ["abc", "1_000", "1d2", Float::NAN].each do |value|
          error = assert_raises(ArgumentError, "#{model.class}##{attribute} = #{value.inspect}") do
            model.public_send(:"#{attribute}=", value)
          end
          assert_match(/\A#{attribute} must be a decimal, got /, error.message)
        end
        after = model.public_send(attribute)
        before.nil? ? assert_nil(after, "#{model.class}##{attribute}") : assert_equal(before, after, "#{model.class}##{attribute}")
      end
    end
  end

  # Until 0.14 a Float assigned through a writer stayed a Float, and both
  # writers wrote 0.30000000000000004 as amount due
  def test_writers_write_a_float_assigned_through_a_writer_without_its_noise
    totals = MonetaryTotals.new(line_extension_amount: "100", tax_exclusive_amount: "100",
                                tax_inclusive_amount: "119", payable_amount: "119")
    totals.payable_amount = 0.1 + 0.2
    totals.prepaid_amount = 1.0e-05
    assert_instance_of BigDecimal, totals.payable_amount
    assert_instance_of BigDecimal, totals.prepaid_amount
    invoice = Invoice.new(number: "RE-1", issue_date: Date.new(2024, 6, 15), currency_code: "EUR", monetary_totals: totals)

    { Zugpferd::UBL::Writer => %w[PayableAmount PrepaidAmount],
      Zugpferd::CII::Writer => %w[DuePayableAmount TotalPrepaidAmount] }.each do |writer, (payable, prepaid)|
      doc = Nokogiri::XML(writer.new.write(invoice))

      assert_equal "0.3", doc.at_xpath("//*[local-name() = '#{payable}']").text, writer.name
      assert_equal "0.00001", doc.at_xpath("//*[local-name() = '#{prepaid}']").text, writer.name
    end
  end

  private

  # One of each model with decimals, in the order of KINDS
  def models
    [
      LineItem.new(id: "1", invoiced_quantity: 1, unit_code: "C62", line_extension_amount: 1),
      Price.new(amount: 1), Item.new(name: "x"),
      MonetaryTotals.new(line_extension_amount: 1, tax_exclusive_amount: 1, tax_inclusive_amount: 1, payable_amount: 1),
      TaxBreakdown.new(tax_amount: 1, currency_code: "EUR"),
      TaxSubtotal.new(taxable_amount: 1, tax_amount: 1, category_code: "S", currency_code: "EUR"),
      AllowanceCharge.new(charge_indicator: true, amount: 1),
    ]
  end
end
