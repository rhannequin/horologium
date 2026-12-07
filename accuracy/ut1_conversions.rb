# frozen_string_literal: true

module Accuracy
  class Ut1Conversions
    NAME = "ut1_conversions"
    PRECISIONS = %i[standard exact].freeze
    NANOSECONDS_PER_DAY = 86_400 * 1_000_000_000
    TOLERANCE_NS = 1

    class FixedDeltaT
      def initialize(seconds)
        @seconds = seconds
      end

      def delta_t_at(_julian_date)
        @seconds
      end

      def provenance_at(_julian_date)
        :measured
      end
    end

    # @return [Hash{String => String}] the description of each check, by name
    def self.descriptions
      PRECISIONS.to_h do |precision|
        [
          "#{NAME}_#{precision}",
          "TAI converted to UT1 at #{precision} precision with the delta T " \
            "of each case, against astropy"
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
        quantities: [
          Quantity.new(
            name: :ut1,
            unit: "ns",
            differences: differences(precision),
            max_tolerance: TOLERANCE_NS,
            cases: fixture["cases"].map do |reference|
              "TAI #{reference["tai"].join(" + ")}"
            end
          )
        ]
      )
    end

    # @param precision [Symbol] :standard or :exact
    # @return [Array<Float>] Horologium minus astropy, in nanoseconds
    def differences(precision)
      fixture["cases"].map do |reference|
        tai = reference["tai"]
        jd1, jd2 = reference["ut1"]

        actual = with_delta_t(reference["delta_t"]) do
          Horologium::Instant
            .from_julian_date(tai[0], tai[1], scale: :tai, precision: precision)
            .as(:julian_date, scale: :ut1, as: :two_part)
            .to_r
        end

        ((actual - (jd1.to_r + jd2.to_r)) * NANOSECONDS_PER_DAY).to_f
      end
    end

    # Runs the block with an EOP source answering +seconds+ for delta T, and
    # the default configuration afterwards.
    #
    # @param seconds [Float]
    # @return [Object] the block's value
    def with_delta_t(seconds)
      Horologium.reset_configuration!
      Horologium.configure { |c| c.eop_source = FixedDeltaT.new(seconds) }
      yield
    ensure
      Horologium.reset_configuration!
    end
  end
end
