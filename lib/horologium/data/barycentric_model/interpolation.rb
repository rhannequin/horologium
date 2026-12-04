# frozen_string_literal: true

module Horologium
  module Data
    module BarycentricModel
      # TDB - TT from the Fairhead & Bretagnon series, interpolated, for
      # {BarycentricModel.tdb_minus_tt} with +interpolated: true+.
      #
      # The terms with a period under 60 days, mostly lunar, are split from
      # the rest of the series, which varies slowly. The slow part is
      # evaluated on nodes 16 days apart and interpolated between them with a
      # Lagrange polynomial on 8 nodes. The whole difference, the interpolated
      # slow part plus the short-period terms, is then evaluated on nodes
      # 2 days apart and interpolated the same way. Between 1900 and 2100 it
      # stays within 0.3 nanoseconds of the full series.
      #
      # A node 16 days apart costs as much as the full series, and a node
      # 2 days apart about a tenth of it, so the nodes around a date are only
      # evaluated when a single one is missing, or once 8 dates have been read
      # within 8 nodes. Until then, the coarser way is used: the slow part
      # interpolated plus the short-period terms, or the full series. Dates
      # read once or far apart cost about as much as the full series, and
      # dates read close together, as in a search or a time series, are
      # interpolated.
      module Interpolation
        # Values of a function on dates evenly spaced, kept once evaluated,
        # and interpolated between them.
        #
        # The nodes and the counts of dates read are kept in Hashes shared by
        # the process, each emptied when it holds 8,192 entries.
        class Grid
          OFFSETS = (-3..4).to_a.freeze

          DENOMINATORS = OFFSETS.map do |offset|
            (OFFSETS - [offset]).reduce(1.0) do |product, other|
              product * (offset - other)
            end
          end.freeze

          MAXIMUM_SIZE = 8_192

          SPAN_SHIFT = 3

          READS_BEFORE_EVALUATING = 8

          # @param spacing [Float] the days between two nodes
          # @yieldparam julian_date [Float] the Julian Date of a node, in TT
          # @yieldreturn [Float] the value of the function at that node
          def initialize(spacing, &evaluate)
            @spacing = spacing
            @evaluate = evaluate
            @nodes = {}
            @reads = {}
          end

          # Whether to interpolate at a date: when at most one of the nodes
          # around it is missing, or when enough dates were read in the same
          # 8 nodes. Otherwise, the date is counted.
          #
          # @param julian_date [Float] the Julian Date in TT, in days
          # @return [Boolean]
          def worth_interpolating?(julian_date)
            index = (julian_date / @spacing).floor
            missing = 0
            OFFSETS.each do |offset|
              missing += 1 unless @nodes.key?(index + offset)
            end
            return true if missing <= 1

            span = index >> SPAN_SHIFT
            reads = @reads.fetch(span, 0) + 1
            return true if reads >= READS_BEFORE_EVALUATING

            @reads.clear if @reads.size >= MAXIMUM_SIZE
            @reads[span] = reads
            false
          end

          # The Lagrange polynomial through the 8 nodes around a date,
          # evaluating the missing ones. The product of the distances to the
          # other nodes is built from the products before and after each
          # node, written out since this is the hot path.
          #
          # @param julian_date [Float] the Julian Date in TT, in days
          # @return [Float] the interpolated value
          def interpolate(julian_date)
            position = julian_date / @spacing
            index = position.floor
            x = position - index

            before1 = x + 3
            before2 = before1 * (x + 2)
            before3 = before2 * (x + 1)
            before4 = before3 * x
            before5 = before4 * (x - 1)
            before6 = before5 * (x - 2)
            before7 = before6 * (x - 3)

            after = x - 4
            sum = node(index + 4) * before7 / DENOMINATORS[7]
            sum += node(index + 3) * before6 * after / DENOMINATORS[6]
            after *= x - 3
            sum += node(index + 2) * before5 * after / DENOMINATORS[5]
            after *= x - 2
            sum += node(index + 1) * before4 * after / DENOMINATORS[4]
            after *= x - 1
            sum += node(index) * before3 * after / DENOMINATORS[3]
            after *= x
            sum += node(index - 1) * before2 * after / DENOMINATORS[2]
            after *= x + 1
            sum += node(index - 2) * before1 * after / DENOMINATORS[1]
            after *= x + 2
            sum + node(index - 3) * after / DENOMINATORS[0]
          end

          private

          # @param index [Integer] the node, counted from Julian Date 0
          # @return [Float] the value of the function at the node
          def node(index)
            @nodes.fetch(index) do
              @nodes.clear if @nodes.size >= MAXIMUM_SIZE
              @nodes[index] = @evaluate.call(index * @spacing)
            end
          end
        end

        SHORT_PERIOD_FREQUENCY = 2 * Math::PI * DAYS_PER_MILLENNIUM / 60

        SHORT_PERIOD_TERMS_BY_POWER = TERMS_BY_POWER.map do |terms|
          terms.select { |_, frequency, _| frequency.abs > SHORT_PERIOD_FREQUENCY }
            .freeze
        end.freeze

        class << self
          # @param tt_julian_date [Float] the Julian Date in TT, in days
          # @return [Float] TDB - TT, in seconds
          def tdb_minus_tt(tt_julian_date)
            unless tt_julian_date.finite?
              return BarycentricModel.tdb_minus_tt(tt_julian_date)
            end
            if @fine.worth_interpolating?(tt_julian_date)
              return @fine.interpolate(tt_julian_date)
            end
            unless @slow.worth_interpolating?(tt_julian_date)
              return BarycentricModel.tdb_minus_tt(tt_julian_date)
            end

            @slow.interpolate(tt_julian_date) + short_period(tt_julian_date)
          end

          private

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

        @slow = Grid.new(16.0) do |julian_date|
          BarycentricModel.tdb_minus_tt(julian_date) - short_period(julian_date)
        end
        @fine = Grid.new(2.0) do |julian_date|
          @slow.interpolate(julian_date) + short_period(julian_date)
        end
      end
      private_constant :Interpolation
    end
  end
end
