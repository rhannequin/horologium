# frozen_string_literal: true

require "test_helper"
require_relative "../support/accuracy_assertions"

class TestDataBarycentricModelAgainstInpop < Minitest::Test
  include AccuracyAssertions

  COMPARISON = Accuracy::BarycentricModel.new
  CHECK = COMPARISON.check

  def test_the_fixture_lists_reference_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_it_stays_within_70_ns_and_35_ns_rms_of_inpop_from_1900_to_2100
    assert_quantity_within(CHECK.name, quantity(:tdb_minus_tt_1900_2100))
  end

  def test_it_stays_within_45_ns_and_31_ns_rms_of_inpop_from_2000_to_2050
    assert_quantity_within(CHECK.name, quantity(:tdb_minus_tt_2000_2050))
  end

  def test_it_agrees_with_inpop_within_5_ns_on_1977_01_01
    assert_operator COMPARISON.differences.fetch(2_443_144.5).abs, :<, 5
  end

  private

  def quantity(name)
    CHECK.quantities.find { |quantity| quantity.name == name }
  end
end
