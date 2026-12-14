# frozen_string_literal: true

require "test_helper"
require_relative "../support/accuracy_assertions"

class TestUT1Conversions < Minitest::Test
  include AccuracyAssertions

  COMPARISON = Accuracy::Ut1Conversions.new

  def teardown
    Horologium.reset_configuration!
  end

  def test_the_fixture_lists_reference_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_it_converts_tai_to_ut1_matching_astropy
    Accuracy::Ut1Conversions::PRECISIONS.each do |precision|
      assert_check_within(COMPARISON.check(precision))
    end
  end

  def test_it_reads_ut1_back_into_tai_across_the_reference_cases
    COMPARISON.fixture["cases"].each do |reference|
      tai = reference["tai"]

      instant, round_trip = COMPARISON.with_delta_t(reference["delta_t"]) do
        instant = Horologium::Instant.from_julian_date(
          tai[0], tai[1], scale: :tai, precision: :exact
        )
        round_trip = Horologium::Instant.from_julian_date(
          instant.as(:julian_date, scale: :ut1, as: :rational),
          scale: :ut1,
          precision: :exact
        )
        [instant, round_trip]
      end

      assert_equal instant, round_trip
    end
  end
end
