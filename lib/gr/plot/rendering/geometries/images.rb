# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Geometries
        module Images
          def draw_image(kvs, img)
            viewport = kvs[:vp].clone
            viewport[3] -= 0.05 if kvs.has_key?(:title)
            vp = kvs[:vp]

            if img.is_a?(String)
              width, height, data = GR.readimage(img)
              raise ArgumentError, "could not read image: #{img}" unless width.positive? && height.positive?
            else
              height, width = Grid.matrix_shape(img)
              cmin, cmax = kvs[:crange]
              cmap = colormap
              data = img.flatten.to_a.map { |value| to_rgba(normalize_color(value, cmin, cmax), cmap) }
            end

            if width * (viewport[3] - viewport[2]) < height * (viewport[1] - viewport[0])
              w = width.to_f / height * (viewport[3] - viewport[2])
              xmin = [0.5 * (viewport[0] + viewport[1] - w), viewport[0]].max
              xmax = [0.5 * (viewport[0] + viewport[1] + w), viewport[1]].min
              ymin = viewport[2]
              ymax = viewport[3]
            else
              h = height.to_f / width * (viewport[1] - viewport[0])
              xmin = viewport[0]
              xmax = viewport[1]
              ymin = [0.5 * (viewport[3] + viewport[2] - h), viewport[2]].max
              ymax = [0.5 * (viewport[3] + viewport[2] + h), viewport[3]].min
            end

            GR.selntran(0)
            GR.setscale(0)
            if kvs[:xflip]
              tmp = xmax
              xmax = xmin
              xmin = tmp
            end
            if kvs[:yflip]
              tmp = ymax
              ymax = ymin
              ymin = tmp
            end
            GR.drawimage(xmin, xmax, ymin, ymax, width, height, data)

            if kvs.has_key?(:title)
              GR.savestate
              GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
              text(0.5 * (viewport[0] + viewport[1]), vp[3], kvs[:title].to_s)
              GR.restorestate
            end
            GR.selntran(1)
          end

          private

          def draw_polar_heatmap(kvs)
            h, w = Grid.matrix_shape(z)
            color_range = heatmap_color_range(z, kvs)
            rows = z.to_a
            rows = rows.map(&:reverse) if kvs[:xflip]
            rows = rows.reverse if kvs[:yflip]
            colors = rows.flatten.map { |value| heatmap_color_index(normalize_heatmap_color(value, color_range, kvs)) }
            angles = x.to_a.map { |value| polar_angle(value, kvs) * 180 / Math::PI }
            radii = y.to_a.map { |value| value / y.last.to_f }
            if kind == :polarheatmap && uniform_edges?(x) && uniform_edges?(y)
              GR.polarcellarray(0, 0, angles.first, angles.last, radii.first, radii.last, w, h, colors)
            else
              GR.nonuniformpolarcellarray(angles, radii, w, h, colors)
            end
            Geometry::ColorData.new(range: color_range)
          end

          def draw_heatmap(kvs)
            h, w = Grid.matrix_shape(z)
            cmap = colormap
            color_range = heatmap_color_range(z, kvs)
            levels = kvs[:levels] || 256
            levels = levels.length unless levels.is_a?(Integer)
            raise ArgumentError, 'heatmap levels must not be empty' unless levels.positive?

            data = z.flatten.to_a.map { |value| normalize_heatmap_color(value, color_range, kvs) }
            if kind == :heatmap && !ENV['GR_SCALE_FACTOR'] && uniform_edges?(x) && uniform_edges?(y)
              rgba = data.map { |v| to_rgba(v, cmap) }
              GR.drawimage(x.first, x.last, y.first, y.last, w, h, rgba)
            else
              colors = data.map { |value| heatmap_color_index(value) }
              GR.nonuniformcellarray(x, y, w, h, colors)
            end
            Geometry::ColorData.new(range: color_range, levels: levels)
          end

          def draw_image_geometry(kvs)
            draw_image(kvs, z)
          end
        end
      end
    end
  end
end
