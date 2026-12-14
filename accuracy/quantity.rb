# frozen_string_literal: true

module Accuracy
  Quantity = Data.define(
    :name, :unit, :differences, :max_tolerance, :rms_tolerance, :cases
  ) do
    def initialize(rms_tolerance: nil, cases: nil, **attributes)
      super
    end

    def count
      differences.size
    end

    def max
      absolute.last
    end

    def rms
      return if differences.empty?

      Math.sqrt(differences.sum { |difference| difference * difference } / count)
    end

    def p99
      absolute[((count - 1) * 0.99).round] unless differences.empty?
    end

    # @return [String, nil] the label of the case with the largest difference,
    #   when the cases are labelled
    def worst_case
      return if cases.nil? || differences.empty?

      cases[differences.each_index.max_by { |index| differences[index].abs }]
    end

    def within_tolerance?
      !differences.empty? && max <= max_tolerance &&
        (rms_tolerance.nil? || rms <= rms_tolerance)
    end

    private

    def absolute
      differences.map(&:abs).sort
    end
  end
end
