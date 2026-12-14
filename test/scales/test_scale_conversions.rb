# frozen_string_literal: true

require "test_helper"
require_relative "../support/accuracy_assertions"

# Cross-checks the TAI to TT, TDB, TCG, TCB and GPS conversions against
# astropy, at both precisions. The comparison lives in
# accuracy/scale_conversions.rb and its reference values in
# test/fixtures/scale_conversions.json.
class TestScaleConversions < Minitest::Test
  include AccuracyAssertions

  COMPARISON = Accuracy::ScaleConversions.new

  def teardown
    Horologium.reset_configuration!
  end

  def test_the_fixture_lists_reference_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_it_converts_tai_to_tt_matching_astropy
    assert_matches_reference("tt")
  end

  def test_it_converts_tai_to_tdb_matching_astropy
    assert_matches_reference("tdb")
  end

  def test_it_converts_tai_to_tcg_matching_astropy
    assert_matches_reference("tcg")
  end

  def test_it_converts_tai_to_tcb_matching_astropy
    assert_matches_reference("tcb")
  end

  def test_it_converts_tai_to_gps_matching_astropy
    assert_matches_reference("gps")
  end

  private

  def assert_matches_reference(scale)
    Accuracy::ScaleConversions::PRECISIONS.each do |precision|
      assert_quantity_within(
        "#{Accuracy::ScaleConversions::NAME}_#{precision}",
        COMPARISON.quantity(scale, precision)
      )
    end
  end
end
