# frozen_string_literal: true

module Horologium
  module Data
    module BarycentricModel
      # TDB - TT from the Fairhead & Bretagnon series, with its slow part
      # interpolated, for {BarycentricModel.tdb_minus_tt} with
      # +interpolated: true+.
      #
      # The terms with a period under 60 days, mostly lunar, are evaluated
      # at every date. The rest of the series varies slowly: it is evaluated
      # on nodes 16 days apart, kept, and interpolated between them with a
      # Lagrange polynomial on 8 nodes. Between 1900 and 2100 the sum stays
      # within 0.3 nanoseconds of the full series.
      #
      # Evaluating a node costs as much as the full series, so the nodes
      # around a date are only evaluated when a single one is missing, or
      # once 8 dates have been read in the same 128 days. Until then, the
      # full series is returned. Dates read once or far apart cost about as
      # much as the full series, and dates read close together, as in a
      # search or a time series, are interpolated.
      #
      # The nodes and the counts of dates read are kept in Hashes shared by
      # the process, each emptied when it holds 8,192 entries, about 360
      # years of nodes.
      module Interpolation
        NODE_SPACING_IN_DAYS = 16.0

        NODE_OFFSETS = (-3..4).to_a.freeze

        DENOMINATORS = NODE_OFFSETS.map do |offset|
          (NODE_OFFSETS - [offset]).reduce(1.0) do |product, other|
            product * (offset - other)
          end
        end.freeze

        MAXIMUM_NODES = 8_192

        SPAN_SHIFT = 3

        READS_BEFORE_INTERPOLATING = 8

        SHORT_PERIOD_FREQUENCY = 2 * Math::PI * DAYS_PER_MILLENNIUM / 60

        SHORT_PERIOD_TERMS_BY_POWER = TERMS_BY_POWER.map do |terms|
          terms.select { |_, frequency, _| frequency.abs > SHORT_PERIOD_FREQUENCY }
            .freeze
        end.freeze

        @nodes = {}
        @visits = {}

        class << self
          # @param tt_julian_date [Float] the Julian Date in TT, in days
          # @return [Float] TDB - TT, in seconds
          def tdb_minus_tt(tt_julian_date)
            unless tt_julian_date.finite?
              return BarycentricModel.tdb_minus_tt(tt_julian_date)
            end

            position = tt_julian_date / NODE_SPACING_IN_DAYS
            index = position.floor
            unless worth_interpolating?(index)
              return BarycentricModel.tdb_minus_tt(tt_julian_date)
            end

            interpolate(index, position - index) + short_period(tt_julian_date)
          end

          private

          # Whether to evaluate the nodes around a date rather than the full
          # series: when at most one of them is missing, or when enough dates
          # were read in the same span. Otherwise, the date is counted.
          #
          # @param index [Integer] the node just before the date
          # @return [Boolean]
          def worth_interpolating?(index)
            missing = 0
            NODE_OFFSETS.each do |offset|
              missing += 1 unless @nodes.key?(index + offset)
            end
            return true if missing <= 1

            span = index >> SPAN_SHIFT
            reads = @visits.fetch(span, 0) + 1
            return true if reads >= READS_BEFORE_INTERPOLATING

            @visits.clear if @visits.size >= MAXIMUM_NODES
            @visits[span] = reads
            false
          end

          # The Lagrange polynomial through the nodes around a date. The
          # product of the distances to the other nodes is built from the
          # products before and after each node.
          #
          # @param index [Integer] the node just before the date
          # @param x [Float] the position of the date after that node, from 0
          #   to 1
          # @return [Float] the slow part of the series, in seconds
          def interpolate(index, x)
            count = NODE_OFFSETS.size
            before = Array.new(count)
            product = 1.0
            i = 0
            while i < count
              before[i] = product
              product *= x - NODE_OFFSETS[i]
              i += 1
            end

            sum = 0.0
            after = 1.0
            i = count - 1
            while i >= 0
              offset = NODE_OFFSETS[i]
              sum += node(index + offset) * before[i] * after / DENOMINATORS[i]
              after *= x - offset
              i -= 1
            end
            sum
          end

          # The slow part of the series at a node: the full series without
          # its short-period terms.
          #
          # @param index [Integer] the node, counted from Julian Date 0
          # @return [Float] the slow part, in seconds
          def node(index)
            @nodes.fetch(index) do
              @nodes.clear if @nodes.size >= MAXIMUM_NODES
              julian_date = index * NODE_SPACING_IN_DAYS
              @nodes[index] = BarycentricModel.tdb_minus_tt(julian_date) -
                short_period(julian_date)
            end
          end

          # @param julian_date [Float] the Julian Date in TT, in days
          # @return [Float] the terms with a period under 60 days, in seconds
          def short_period(julian_date)
            t = (julian_date - J2000) / DAYS_PER_MILLENNIUM
            microseconds = 0.0
            power = SHORT_PERIOD_TERMS_BY_POWER.size - 1
            while power >= 0
              microseconds = microseconds * t + wave(SHORT_PERIOD_TERMS_BY_POWER[power], t)
              power -= 1
            end
            microseconds * 1e-6
          end

          # @param terms [Array<Array(Float, Float, Float)>] each an amplitude
          #   in microseconds, a frequency, and a phase
          # @param t [Float] the time since J2000.0, in Julian millennia
          # @return [Float] the terms summed, in microseconds
          def wave(terms, t)
            sum = 0.0
            i = 0
            count = terms.size
            while i < count
              amplitude, frequency, phase = terms[i]
              sum += amplitude * Math.sin(frequency * t + phase)
              i += 1
            end
            sum
          end
        end
      end
      private_constant :Interpolation
    end
  end
end
