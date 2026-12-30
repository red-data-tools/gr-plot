# frozen_string_literal: true

module GR
  class Plot
    module Histogram
      module_function

      def hist(data, nbins = 0, logarithmic: false)
        x = data.to_a.map { |value| Float(value) }
        raise ArgumentError, 'histogram data must not be empty' if x.empty?

        raise ArgumentError, 'histogram data must be finite' unless x.all?(&:finite?)
        if logarithmic && !x.all?(&:positive?)
          raise ArgumentError, 'histogram data must be positive on a logarithmic sample axis'
        end
        raise ArgumentError, 'histogram bin count must be an integer' unless nbins.is_a?(Integer)

        nbins = (3.3 * Math.log10(x.length)).round + 1 if nbins < 1

        xmin, xmax = x.minmax
        if xmin == xmax
          half_width = xmin.zero? ? 0.5 : xmin.abs * 0.5
          xmin = [xmin - half_width, -Float::MAX].max
          xmax = [xmax + half_width, Float::MAX].min
          if xmin == xmax
            if logarithmic
              xmax = xmax.next_float
            else
              xmin = xmin.prev_float
            end
          end
        end

        edges = if logarithmic
                  log_edges(xmin, xmax, nbins)
                else
                  linear_edges(xmin, xmax, nbins)
                end
        edges[0], edges[-1] = xmin, xmax
        counts = Array.new(nbins, 0)
        x.each do |value|
          edge = edges.bsearch_index { |upper| upper >= value }
          counts[[edge - 1, 0].max] += 1
        end
        [edges, counts]
      end

      def log_edges(xmin, xmax, nbins)
        start = Math.log10(xmin)
        span = Math.log10(xmax) - start
        (0..nbins).map { |i| (10.0**(start + i * span / nbins)).clamp(xmin, xmax) }
      end

      def linear_edges(xmin, xmax, nbins)
        span = xmax - xmin
        (0..nbins).map do |i|
          offset = i * span
          if offset.finite?
            xmin + offset / nbins
          else
            fraction = i.to_f / nbins
            xmin * (1 - fraction) + xmax * fraction
          end
        end
      end

    end
  end
end
