# frozen_string_literal: true

module Accuracy
  class BarycentricModel
    NAME = "barycentric_model"
    FIXTURE = "inpop_time"
    PRESENT_DAY = (2_451_544.5..2_469_807.5)
    DESCRIPTION = "TDB - TT from the Fairhead and Bretagnon series against " \
      "the INPOP21a time ephemeris, from 1900 to 2100 and from 2000 to 2050"

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      {NAME => DESCRIPTION}
    end

    attr_reader :fixture

    def initialize(fixture: Fixture.load(FIXTURE))
      @fixture = fixture
    end

    # @return [Array<Check>]
    def checks
      [check]
    end

    # @param name [String] a key of {.descriptions}
    # @return [Check]
    def check_for(name)
      raise KeyError, "unknown check: #{name}" unless name == NAME

      check
    end

    # @return [Check]
    def check
      all = differences
      present_day = all.select do |julian_date, _value|
        PRESENT_DAY.cover?(julian_date)
      end

      Check.new(
        name: NAME,
        description: DESCRIPTION,
        fixture: FIXTURE,
        source: fixture.fetch("source"),
        configuration: {},
        quantities: [
          Quantity.new(
            name: :tdb_minus_tt_1900_2100,
            unit: "ns",
            differences: all.values,
            max_tolerance: 70,
            rms_tolerance: 35,
            cases: all.keys.map { |julian_date| "TDB JD #{julian_date}" }
          ),
          Quantity.new(
            name: :tdb_minus_tt_2000_2050,
            unit: "ns",
            differences: present_day.values,
            max_tolerance: 45,
            rms_tolerance: 31,
            cases: present_day.keys.map { |julian_date| "TDB JD #{julian_date}" }
          )
        ]
      )
    end

    # @return [Hash{Float => Float}] the model minus INPOP, in nanoseconds,
    #   by TDB Julian Date
    def differences
      fixture["cases"].to_h do |julian_date, tt_minus_tdb|
        tdb_minus_tt =
          Horologium::Data::BarycentricModel.tdb_minus_tt(julian_date)

        [julian_date, (tdb_minus_tt + tt_minus_tdb) * 1e9]
      end
    end
  end
end
