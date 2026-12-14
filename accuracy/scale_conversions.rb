# frozen_string_literal: true

module Accuracy
  class ScaleConversions
    NAME = "scale_conversions"
    SCALES = %w[tt tdb tcg tcb gps].freeze
    PRECISIONS = %i[standard exact].freeze
    NANOSECONDS_PER_DAY = 86_400 * 1_000_000_000
    TOLERANCE_NS = 1

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      PRECISIONS.to_h do |precision|
        [
          "#{NAME}_#{precision}",
          "TAI converted to TT, TDB, TCG, TCB and GPS at #{precision} " \
            "precision, against astropy"
        ]
      end
    end

    attr_reader :fixture

    def initialize(fixture: Fixture.load(NAME))
      @fixture = fixture
    end

    # @return [Array<Check>]
    def checks
      PRECISIONS.map { |precision| check(precision) }
    end

    # @param name [String] a key of {.descriptions}
    # @return [Check]
    def check_for(name)
      check(PRECISIONS.find { |precision| "#{NAME}_#{precision}" == name } ||
        raise(KeyError, "unknown check: #{name}"))
    end

    # @param precision [Symbol] :standard or :exact
    # @return [Check]
    def check(precision)
      name = "#{NAME}_#{precision}"

      Check.new(
        name: name,
        description: self.class.descriptions.fetch(name),
        fixture: NAME,
        source: fixture.fetch("source"),
        configuration: {precision: precision},
        quantities: SCALES.map { |scale| quantity(scale, precision) }
      )
    end

    # @param scale [String] "tt", "tdb", "tcg", "tcb" or "gps"
    # @param precision [Symbol] :standard or :exact
    # @return [Quantity]
    def quantity(scale, precision)
      Quantity.new(
        name: scale.to_sym,
        unit: "ns",
        differences: differences(scale, precision),
        max_tolerance: TOLERANCE_NS,
        cases: labels
      )
    end

    # Each Julian Date is compared as its two parts turned into an exact
    # Rational, not as a single Float. A Float Julian Date at a modern date is
    # only good to tens of microseconds, so a single-Float comparison could not
    # see a nanosecond error; the two parts keep the comparison below a
    # nanosecond, which is where the conversions are meant to be.
    #
    # @param scale [String] "tt", "tdb", "tcg", "tcb" or "gps"
    # @param precision [Symbol] :standard or :exact
    # @return [Array<Float>] Horologium minus astropy, in nanoseconds
    def differences(scale, precision)
      fixture["cases"].map do |reference|
        tai = reference["tai"]
        jd1, jd2 = reference[scale]
        actual = Horologium::Instant
          .from_julian_date(tai[0], tai[1], scale: :tai, precision: precision)
          .as(:julian_date, scale: scale.to_sym, as: :two_part)
          .to_r

        ((actual - (jd1.to_r + jd2.to_r)) * NANOSECONDS_PER_DAY).to_f
      end
    end

    # @return [Array<String>] the TAI Julian Date of each case
    def labels
      fixture["cases"].map { |reference| "TAI #{reference["tai"].join(" + ")}" }
    end
  end
end
