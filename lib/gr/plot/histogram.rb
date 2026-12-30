# frozen_string_literal: true

module GR
  class Plot
    module Histogram
      module_function

      def hist(data, nbins = 0)
        x = data.to_a.map { |value| Float(value) }
        raise ArgumentError, 'histogram data must not be empty' if x.empty?

        raise ArgumentError, 'histogram data must be finite' unless x.all?(&:finite?)
        raise ArgumentError, 'histogram bin count must be an integer' unless nbins.is_a?(Integer)

        nbins = (3.3 * Math.log10(x.length)).round + 1 if nbins < 1

        xmin, xmax = x.minmax
        if xmin == xmax
          half_width = xmin.zero? ? 0.5 : xmin.abs * 0.5
          xmin = [xmin - half_width, -Float::MAX].max
          xmax = [xmax + half_width, Float::MAX].min
          xmin = xmin.prev_float if xmin == xmax
        end

        span = xmax - xmin
        edges = (0..nbins).map do |i|
          offset = i * span
          if offset.finite?
            xmin + offset / nbins
          else
            fraction = i.to_f / nbins
            xmin * (1 - fraction) + xmax * fraction
          end
        end
        counts = Array.new(nbins, 0)
        edges[-1] = xmax
        x.each do |value|
          edge = edges.bsearch_index { |upper| upper >= value }
          counts[[edge - 1, 0].max] += 1
        end
        [edges, counts]
      end
    end
  end
end
