# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Geometry
        include Coordinates
        include Drawing
        include Geometries::Curves
        include Geometries::Bars
        include Geometries::Fields
        include Geometries::Images
        include Geometries::Volumes

        ColorData = Struct.new(:range, :levels, :range_key, keyword_init: true)

        DRAW_METHODS = {
          line: :draw_line,
          step: :draw_stairs,
          stairs: :draw_stairs,
          scatter: :draw_scatter,
          stem: :draw_stem,
          bar: :draw_bar,
          hist: :draw_histogram,
          polarhist: :draw_polar_histogram,
          polarheatmap: :draw_polar_heatmap,
          nonuniformpolarheatmap: :draw_polar_heatmap,
          contour: :draw_contour,
          contourf: :draw_contour,
          hexbin: :draw_hexbin,
          heatmap: :draw_heatmap,
          nonuniformheatmap: :draw_heatmap,
          wireframe: :draw_wireframe,
          surface: :draw_surface,
          volume: :draw_volume,
          plot3: :draw_line3d,
          scatter3: :draw_scatter3d,
          imshow: :draw_image_geometry,
          isosurface: :draw_isosurface_geometry,
          polar: :draw_polar,
          trisurf: :draw_triangular_surface,
          tricont: :draw_triangular_contour,
          shade: :draw_shade
        }.freeze
        private_constant :DRAW_METHODS

        attr_reader :kind, :x, :y, :z, :c, :spec

        def initialize(kind, x = nil, y = nil, z = nil, c = nil, spec = nil)
          @kind, @x, @y, @z, @c, @spec = kind, x, y, z, c, spec
        end

        def validate
          raise ArgumentError, "unknown geometry type: #{kind}" unless DRAW_METHODS.key?(kind)
          return unless %i[step stairs polar].include?(kind)

          unless x.respond_to?(:length) && y.respond_to?(:length)
            raise ArgumentError, "#{kind} requires two coordinate sequences"
          end
          check_point_lengths(x, y)
        end

        def drawable?
          !(x&.empty? || y&.empty?)
        end

        def draw(options)
          return unless drawable?

          with_gr_state do
            GR.settransparency(options[:alpha]) if options.has_key?(:alpha)
            result = send(DRAW_METHODS.fetch(kind), options)
            color_data = result if COLORBAR_KINDS.include?(kind)
            yield color_data if block_given?
            color_data
          end
        end

        private

        def line_spec(options)
          spec || options[:spec] || ''
        end

        def set_marker_style(kvs)
          GR.setmarkersize(kvs[:markersize] || 1)
          GR.setborderwidth(kvs[:borderwidth] || 1)
        end

        def colormap
          # rgb
          Array.new(256) do |colorind|
            color = GR.inqcolor(1000 + colorind)
            [(color & 0xff)         / 255.0,
             ((color >> 8)  & 0xff) / 255.0,
             ((color >> 16) & 0xff) / 255.0]
          end
        end

        def to_rgba(value, cmap)
          return 0 if value.nan?

          r, g, b = cmap[(value * 255).round]
          (255 << 24) + ((b * 255).round << 16) + ((g * 255).round << 8) + (r * 255).round
        end

        def check_point_lengths(*coordinates)
          GRCommons::GRCommonUtils.equal_length(*coordinates.compact)
        end

        def color_indices(values, kvs)
          cmin, cmax = kvs[:crange]
          values.map { |value| heatmap_color_index(normalize_color(value, cmin, cmax)) }
        end

        def heatmap_color_range(z, kvs)
          log = kvs[:scale] & GR::OPTION_Z_LOG != 0
          data_range = log ? extrema(z, positive: true) : kvs[:crange]
          min, max = data_range
          limits = kvs[:clim] if log
          axis_range(min, max, limits, positive: log)
        end

        def normalize_heatmap_color(value, range, kvs)
          if kvs[:scale] & GR::OPTION_Z_LOG != 0
            return Float::NAN unless value.finite? && value.positive?

            return normalize_color(Math.log10(value), *range.map { |limit| Math.log10(limit) })
          end

          normalize_color(value, *range)
        end

        def heatmap_color_index(value)
          value.nan? ? -1 : (1000 + value * 255).round
        end

        def uniform_edges?(edges)
          step = (edges.last - edges.first).to_f / (edges.length - 1)
          edges.each_cons(2).all? { |left, right| ((right - left) - step).abs <= step * 1e-6 }
        end

        def normalize_color(c, cmin, cmax)
          # NOTE: narray.map{|i| normalize_color(i)} There's room for speedup.
          return Float::NAN if c.nil? || !c.finite? || cmin > cmax

          c = c.clamp(cmin, cmax).to_f - cmin
          c /= (cmax - cmin) if cmin != cmax
          c
        end

        def scattered_grid_data?(x, y, z)
          (!narray?(z) || z.ndim == 1) && x.length == z.length && y.length == z.length
        end

        def narray?(data)
          GRCommons::GRCommonUtils.narray?(data)
        end
      end
    end
  end
end
