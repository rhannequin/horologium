# frozen_string_literal: true

require "test_helper"

# The reference values are geocentric, from pyerfa 2.0.1.5:
# erfa.dtdb(tt_julian_date, 0.0, 0.0, 0.0, 0.0, 0.0), which zeroes the observer
# terms and leaves the Fairhead & Bretagnon series alone.
class TestDataBarycentricModel < Minitest::Test
  def test_it_matches_erfa_at_j2000
    assert_in_delta(-9.930719894379447e-05,
      Horologium::Data::BarycentricModel.tdb_minus_tt(2_451_545.0),
      1e-13)
  end

  def test_it_matches_erfa_at_a_modern_date
    assert_in_delta 0.0014650900971434394,
      Horologium::Data::BarycentricModel.tdb_minus_tt(2_460_796.5),
      1e-13
  end

  def test_it_matches_erfa_a_century_back
    assert_in_delta(-3.33217401016821e-05,
      Horologium::Data::BarycentricModel.tdb_minus_tt(2_415_020.0),
      1e-13)
  end

  def test_it_matches_erfa_a_century_ahead
    assert_in_delta(-8.99476629850571e-05,
      Horologium::Data::BarycentricModel.tdb_minus_tt(2_488_069.5),
      1e-13)
  end

  def test_it_agrees_with_the_usno_short_formula
    dates.each do |julian_date|
      assert_in_delta usno(julian_date),
        Horologium::Data::BarycentricModel.tdb_minus_tt(julian_date),
        1e-5
    end
  end

  def test_the_difference_stays_within_two_milliseconds
    dates.each do |julian_date|
      assert_operator(
        Horologium::Data::BarycentricModel.tdb_minus_tt(julian_date).abs,
        :<,
        2e-3
      )
    end
  end

  def test_interpolated_stays_within_a_nanosecond_of_the_series
    julian_dates = Array.new(1_000) { |i| 2_415_020.5 + (i * 73.1) + (i % 7 * 0.29) }

    with_empty_cache do
      julian_dates.each do |julian_date|
        assert_in_delta Horologium::Data::BarycentricModel.tdb_minus_tt(julian_date),
          interpolated(julian_date),
          1e-9
      end
    end
  end

  def test_interpolated_stays_within_a_nanosecond_far_from_j2000
    with_empty_cache do
      [2_287_184.5, 2_597_641.5].each do |julian_date|
        assert_in_delta Horologium::Data::BarycentricModel.tdb_minus_tt(julian_date),
          interpolated(julian_date),
          1e-9
      end
    end
  end

  def test_interpolated_matches_the_series_on_a_node
    with_empty_cache do
      # 2_460_000 is a multiple of the 16 days between two nodes
      assert_in_delta Horologium::Data::BarycentricModel.tdb_minus_tt(2_460_000.0),
        interpolated(2_460_000.0),
        1e-15
    end
  end

  def test_interpolated_reads_a_date_far_from_the_others_from_the_series
    with_empty_cache do
      assert_equal Horologium::Data::BarycentricModel.tdb_minus_tt(2_460_000.3),
        Horologium::Data::BarycentricModel.tdb_minus_tt(
          2_460_000.3,
          interpolated: true
        )
      assert_empty interpolation.instance_variable_get(:@nodes)
    end
  end

  def test_interpolated_evaluates_nodes_once_dates_are_read_close_together
    with_empty_cache do
      8.times do |day|
        Horologium::Data::BarycentricModel.tdb_minus_tt(
          2_460_000.3 + day,
          interpolated: true
        )
      end

      assert_equal 8, interpolation.instance_variable_get(:@nodes).size
    end
  end

  def test_interpolated_reads_a_non_finite_date_from_the_series
    assert_predicate Horologium::Data::BarycentricModel.tdb_minus_tt(
      Float::NAN,
      interpolated: true
    ), :nan?
  end

  def test_interpolated_keeps_a_bounded_number_of_nodes
    with_empty_cache do
      nodes = interpolation.instance_variable_get(:@nodes)
      8_192.times { |index| nodes[-index - 1] = 0.0 }

      interpolated(1_000_000.5)

      assert_operator nodes.size, :<=, 8
    end
  end

  def test_interpolated_keeps_a_bounded_number_of_reads
    with_empty_cache do
      visits = interpolation.instance_variable_get(:@visits)
      8_192.times { |index| visits[-index - 1] = 1 }

      Horologium::Data::BarycentricModel.tdb_minus_tt(
        1_000_000.5,
        interpolated: true
      )

      assert_equal 1, visits.size
    end
  end

  private

  def interpolation
    Horologium::Data::BarycentricModel.const_get(:Interpolation)
  end

  # Reads a date as often as it takes for its nodes to be evaluated
  def interpolated(julian_date)
    Array.new(8) do
      Horologium::Data::BarycentricModel.tdb_minus_tt(
        julian_date,
        interpolated: true
      )
    end.last
  end

  def with_empty_cache
    nodes = interpolation.instance_variable_get(:@nodes)
    visits = interpolation.instance_variable_get(:@visits)
    saved_nodes = nodes.dup
    saved_visits = visits.dup
    nodes.clear
    visits.clear
    yield
  ensure
    nodes.replace(saved_nodes)
    visits.replace(saved_visits)
  end

  def dates
    [2_451_545.0, 2_460_796.5, 2_455_197.5, 2_415_020.0, 2_488_069.5]
  end

  def usno(julian_date)
    t = (julian_date - 2_451_545.0) / 36_525.0
    0.001657 * Math.sin(628.3076 * t + 6.2401) +
      0.000022 * Math.sin(575.3385 * t + 4.2970) +
      0.000014 * Math.sin(1256.6152 * t + 6.1969) +
      0.000005 * Math.sin(606.9777 * t + 4.0212) +
      0.000005 * Math.sin(52.9691 * t + 0.4444) +
      0.000002 * Math.sin(21.3299 * t + 5.5431) +
      0.000010 * t * Math.sin(628.3076 * t + 4.2490)
  end
end
