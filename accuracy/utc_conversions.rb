# frozen_string_literal: true

module Accuracy
  class UtcConversions
    NAME = "utc_conversions"
    NANOSECONDS_PER_DAY = 86_400 * 1_000_000_000
    TOLERANCE_NS = 1
    DESCRIPTION = "UTC calendar times converted to TAI, leap seconds " \
      "included, against astropy"

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      {NAME => DESCRIPTION}
    end

    attr_reader :fixture

    def initialize(fixture: Fixture.load(NAME))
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
      Check.new(
        name: NAME,
        description: DESCRIPTION,
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {precision: :exact},
        quantities: [
          Quantity.new(
            name: :tai,
            unit: "ns",
            differences: differences,
            max_tolerance: TOLERANCE_NS,
            cases: fixture["cases"].map do |reference|
              "UTC #{reference["utc"].join(" ")}"
            end
          )
        ]
      )
    end

    # TAI is compared as its two parts turned into an exact Rational, not as a
    # single Float, so the comparison stays below a nanosecond where a single
    # Float would lose tens of microseconds.
    #
    # @return [Array<Float>] Horologium minus astropy, in nanoseconds
    def differences
      fixture["cases"].map do |reference|
        year, month, day, hour, minute, second = reference["utc"]
        jd1, jd2 = reference["tai"]
        actual = Horologium::Instant
          .from_utc(
            year, month, day, hour, minute, exact_second(second),
            precision: :exact
          )
          .as(:julian_date, scale: :tai, as: :two_part)
          .to_r

        ((actual - (jd1.to_r + jd2.to_r)) * NANOSECONDS_PER_DAY).to_f
      end
    end

    private

    def exact_second(text)
      text.include?(".") ? Rational(text) : Integer(text, 10)
    end
  end
end
