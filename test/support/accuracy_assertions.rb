# frozen_string_literal: true

require_relative "../../accuracy/all"

module AccuracyAssertions
  # @param check [Accuracy::Check]
  # @return [void]
  def assert_check_within(check)
    check.quantities.each do |quantity|
      assert_quantity_within(check.name, quantity)
    end
  end

  # @param check_name [String]
  # @param quantity [Accuracy::Quantity]
  # @return [void]
  def assert_quantity_within(check_name, quantity)
    label = "#{check_name} #{quantity.name}"

    refute_empty quantity.differences, "#{label}: no cases"

    report = format(
      "%s over %d cases: max %.6g %s, RMS %.6g %s",
      label, quantity.count,
      quantity.max, quantity.unit, quantity.rms, quantity.unit
    )
    report += ", largest at #{quantity.worst_case}" if quantity.worst_case

    assert_operator quantity.max, :<=, quantity.max_tolerance,
      "#{report} (max allowed #{quantity.max_tolerance})"
    return unless quantity.rms_tolerance

    assert_operator quantity.rms, :<=, quantity.rms_tolerance,
      "#{report} (RMS allowed #{quantity.rms_tolerance})"
  end
end
