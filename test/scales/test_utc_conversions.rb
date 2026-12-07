# frozen_string_literal: true

require "test_helper"
require_relative "../support/accuracy_assertions"

# Cross-checks the UTC to TAI conversion against astropy, the leap second
# included. The comparison lives in accuracy/utc_conversions.rb and its
# reference values in test/fixtures/utc_conversions.json.
class TestUtcConversions < Minitest::Test
  include AccuracyAssertions

  COMPARISON = Accuracy::UtcConversions.new

  def teardown
    Horologium.reset_configuration!
  end

  def test_the_fixture_lists_reference_cases
    refute_empty COMPARISON.fixture["cases"]
  end

  def test_it_converts_utc_to_tai_matching_astropy
    assert_check_within(COMPARISON.check)
  end
end
