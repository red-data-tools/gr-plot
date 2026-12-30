# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Coordinates
        THETA_ZERO_LOCATION = {
          'E' => 0,
          'N' => Math::PI / 2,
          'W' => Math::PI,
          'S' => 1.5 * Math::PI
        }.freeze

        private

        # https://gist.github.com/rysk-t/8d1aef0fb67abde1d259#gistcomment-1925021
        def linspace(low, high, num)
          return [low] if num == 1

          [*0..(num - 1)].collect { |i| low + i.to_f * (high - low) / (num - 1) }
        end

        def fix_minmax(a, b)
          if a == b
            padding = a.zero? ? 0.1 : a.abs * 0.1
            a -= padding
            b += padding
          end
          [a, b]
        end

        def axis_range(min, max, limits, positive:)
          min, max = positive ? [1.0, 10.0] : [0.0, 1.0] if min > max
          lower, upper = limits&.first, limits&.last
          min = lower if lower
          max = upper if upper
          unless min.finite? && max.finite? && (!positive || [min, max].all?(&:positive?))
            raise ArgumentError, 'axis limits must be finite and positive on a logarithmic axis'
          end
          if min > max && lower && upper
            raise ArgumentError, 'axis limits must be in increasing order'
          elsif min >= max && lower && !upper
            max = fix_minmax(min, min).last
          elsif min >= max && upper && !lower
            min = fix_minmax(max, max).first
          end
          fix_minmax(min, max)
        end

        def extrema(a, positive: false)
          a = a.flatten if a.is_a?(Array) && a.first.is_a?(Array)
          amin = Float::INFINITY
          amax = -Float::INFINITY
          a.each do |el|
            next if el.nil? || !el.finite? || (positive && !el.positive?)

            amin = el if el < amin
            amax = el if el > amax
          end
          [amin, amax]
        end

        def auto_tick(amin, amax)
          scale = 10.0**Math.log10(amax - amin).truncate
          tick_size = [5.0, 2.0, 1.0, 0.5, 0.2, 0.1, 0.05, 0.02, 0.01]
          tick = 1.0
          tick_size.each_with_index do |tsize, i|
            n = ((amax - amin) / scale / tsize).truncate
            if n > 7
              tick = tick_size[i - 1]
              break
            end
          end
          tick * scale
        end

        def polar_angle(angle, options)
          sign = (options[:theta_direction] || 1).positive? ? 1 : -1
          offset = THETA_ZERO_LOCATION.fetch(options[:theta_zero_location] || 'E')
          sign * angle + offset
        end

        def stem_baseline(options)
          baseline = options[:baseline] || (options[:ylog] ? 1 : 0)
          unless baseline.finite? && (!options[:ylog] || baseline.positive?)
            raise ArgumentError, 'stem baseline must be finite and positive on a logarithmic axis'
          end

          baseline
        end
      end
    end
  end
end
