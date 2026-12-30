# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Geometries
        module Curves
          def draw_polar_path(kvs, θ, ρ, mask = 0)
            window = kvs[:window]
            rmin = window[2]
            rmax = window[3]
            ρ = ρ.to_a.map { |i| (i - rmin).fdiv(rmax - rmin) }
            n = ρ.length
            x = []
            y = []
            n.times do |i|
              angle = polar_angle(θ[i], kvs)
              x << ρ[i] * Math.cos(angle)
              y << ρ[i] * Math.sin(angle)
            end
            if hasline(mask)
              GR.setlinewidth(kvs[:linewidth] || 1)
              GR.polyline(x, y)
            end
            if hasmarker(mask)
              set_marker_style(kvs)
              GR.polymarker(x, y)
            end
          end

          private

          def draw_line(kvs)
            mask = GR.uselinespec(line_spec(kvs))
            if hasline(mask)
              linewidth = kvs[:linewidth] || 1
              GR.setlinewidth(linewidth)
              if c
                check_point_lengths(x, y, c)
                width = (100 * linewidth).round
                attributes = color_indices(c, kvs).flat_map do |index|
                  color = GR.inqcolor(index.negative? ? GR.inqlinecolorind : index)
                  [width, color]
                end
                GR.gdp(x, y, GR::GDP_DRAW_LINES, attributes)
              else
                GR.polyline(x, y)
              end
            end
            if hasmarker(mask)
              set_marker_style(kvs)
              GR.polymarker(x, y)
            end
          end

          def draw_stairs(kvs)
            mask = GR.uselinespec(line_spec(kvs))
            if hasline(mask)
              GR.setlinewidth(kvs[:linewidth] || 1)
              where = kvs[:where] || 'mid'
              n = x.length
              xs = [x[0]]
              case where
              when 'pre'
                ys = [y[0]]
                (n - 1).times do |i|
                  xs << x[i]     << x[i + 1]
                  ys << y[i + 1] << y[i + 1]
                end
              when 'post'
                ys = [y[0]]
                (n - 1).times do |i|
                  xs << x[i + 1] << x[i + 1]
                  ys << y[i]     << y[i + 1]
                end
              else
                ys = []
                (n - 1).times do |i|
                  xs << 0.5 * (x[i] + x[i + 1]) << 0.5 * (x[i] + x[i + 1])
                  ys << y[i] << y[i]
                end
                xs << x[n - 1]
                ys << y[n - 1] << y[n - 1]
              end
              GR.polyline(xs, ys)
            end
            if hasmarker(mask)
              set_marker_style(kvs)
              GR.polymarker(x, y)
            end
          end

          def draw_scatter(kvs)
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(line_spec(kvs))
            set_marker_style(kvs)
            if c
              check_point_lengths(x, y, z, c)
              color_indices(c, kvs).each_with_index do |index, i|
                next if index.negative?

                GR.setmarkercolorind(index)
                GR.setmarkersize(z[i]) if z
                GR.polymarker([x[i]], [y[i]])
              end
            else
              GR.polymarker(x, y, z)
            end
          end

          def draw_stem(kvs)
            check_point_lengths(x, y)
            baseline = stem_baseline(kvs)
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(line_spec(kvs))
            set_marker_style(kvs)
            GR.setlinewidth(kvs[:linewidth] || 1)
            x.to_a.zip(y.to_a).each do |xi, yi|
              GR.polyline([xi, xi], [baseline, yi])
              GR.polymarker([xi], [yi])
            end
            GR.setlinecolorind(1)
            GR.polyline(kvs[:window][0..1], [baseline, baseline])
          end

          def draw_line3d(kvs)
            mask = GR.uselinespec(line_spec(kvs))
            if hasline(mask)
              GR.setlinewidth(kvs[:linewidth] || 1)
              GR.polyline3d(x, y, z)
            end
            if hasmarker(mask)
              set_marker_style(kvs)
              GR.polymarker3d(x, y, z)
            end
          end

          def draw_scatter3d(kvs)
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(line_spec(kvs))
            set_marker_style(kvs)
            if c
              check_point_lengths(x, y, z, c)
              color_indices(c, kvs).each_with_index do |index, i|
                next if index.negative?

                GR.setmarkercolorind(index)
                GR.polymarker3d([x[i]], [y[i]], [z[i]])
              end
            else
              GR.polymarker3d(x, y, z)
            end
          end

          def draw_polar(kvs)
            mask = GR.uselinespec(line_spec(kvs))
            draw_polar_path(kvs, x, y, mask)
          end
        end
      end
    end
  end
end
