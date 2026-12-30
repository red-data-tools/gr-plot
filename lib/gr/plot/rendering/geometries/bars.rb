# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Geometries
        module Bars
          private

          def draw_bar(_options)
            (0...x.length).step(2) do |i|
              GR.setfillcolorind(989)
              GR.setfillintstyle(GR::INTSTYLE_SOLID)
              GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
              GR.setfillcolorind(1)
              GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
              GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
            end
          end

          def draw_histogram(kvs)
            horizontal = kvs[:horizontal]
            edges, counts = horizontal ? [y, x] : [x, y]
            baseline = kvs[:window][horizontal ? 0 : 2]
            count_log_option = horizontal ? GR::OPTION_X_LOG : GR::OPTION_Y_LOG
            log_counts = kvs[:scale] & count_log_option != 0
            counts.each_with_index do |count, i|
              next if log_counts && count.zero?

              bounds = [edges[i], edges[i + 1]]
              height = [baseline, count]
              rectangle = horizontal ? height + bounds : bounds + height
              GR.setfillcolorind(989)
              GR.setfillintstyle(GR::INTSTYLE_SOLID)
              GR.fillrect(*rectangle)
              GR.setfillcolorind(1)
              GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
              GR.fillrect(*rectangle)
            end
          end

          def draw_polar_histogram(kvs)
            ymin, ymax = kvs[:window][2..3]
            angles = x.map { |value| polar_angle(value, kvs) * 180 / Math::PI }
            y.each_with_index do |count, i|
              radius = (count - ymin) / (ymax - ymin).to_f
              next unless radius.positive?

              GR.setfillcolorind(989)
              GR.setfillintstyle(GR::INTSTYLE_SOLID)
              GR.fillarc(-radius, radius, -radius, radius, angles[i], angles[i + 1])
              GR.setfillcolorind(1)
              GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
              GR.fillarc(-radius, radius, -radius, radius, angles[i], angles[i + 1])
            end
          end
        end
      end
    end
  end
end
