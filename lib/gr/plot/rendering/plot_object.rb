# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class PlotObject
        include Coordinates
        include Drawing
        extend Forwardable

        attr_reader :kvs, :args, :axes, :viewport, :legend

        def_delegator :viewport, :apply, :set_viewport
        def_delegator :legend, :draw, :draw_legend
        def_delegator :colorbar_component, :draw, :colorbar
        def_delegator :style, :rgb
        def_delegators :axes, :set_window, :apply_window, :draw_axes, :draw_polar_axes

        def initialize(args, options, scheme:)
          @args = args
          @kvs = options
          @style = Style.new(options, scheme)
          @axes = Axes.new(args, options)
          @legend = Legend.new(args, options)
          @viewport = Viewport.new(options, Workstation.new(options), legend)
          @colorbar_component = Colorbar.new(options)
        end

        def kind
          kvs[:kind] || :line
        end


        def plot_polar(θ, ρ, mask = 0)
          window = kvs[:window]
          rmin = window[2]
          rmax = window[3]
          ρ = ρ.map { |i| (i - rmin) / (rmax - rmin) }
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
            set_marker_style
            GR.polymarker(x, y)
          end
        end

        def plot_img(img)
          viewport = kvs[:vp].clone
          viewport[3] -= 0.05 if kvs.has_key?(:title)
          vp = kvs[:vp]

          if img.is_a?(String)
            width, height, data = GR.readimage(img)
            raise ArgumentError, "could not read image: #{img}" unless width.positive? && height.positive?
          else
            height, width = img.shape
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

        def plot_iso(v)
          vmin, vmax = v.minmax
          isovalue = kvs[:isovalue] || 0.5
          return if vmin == vmax || !isovalue.between?(vmin, vmax)

          viewport = kvs[:viewport]

          if viewport[3] - viewport[2] < viewport[1] - viewport[0]
            width = viewport[3] - viewport[2]
            centerx = 0.5 * (viewport[0] + viewport[1])
            xmin = [centerx - 0.5 * width, viewport[0]].max
            xmax = [centerx + 0.5 * width, viewport[1]].min
            ymin = viewport[2]
            ymax = viewport[3]
          else
            height = viewport[1] - viewport[0]
            centery = 0.5 * (viewport[2] + viewport[3])
            xmin = viewport[0]
            xmax = viewport[1]
            ymin = [centery - 0.5 * height, viewport[2]].max
            ymax = [centery + 0.5 * height, viewport[3]].min
          end

          max_uint = (2**16 - 1)
          values = Numo::UInt16.cast(((v - vmin) / (vmax - vmin) * max_uint).round)
          nx, ny, nz = v.shape
          level = ((isovalue - vmin) / (vmax - vmin) * max_uint).round
          rotation = ((kvs[:rotation] || 40) * Math::PI / 180.0)
          tilt = ((kvs[:tilt] || 60) * Math::PI / 180.0)
          r = 2.5
          require 'gr3'
          GR3.clear
          mesh = GR3.createisosurfacemesh(values, [2.0 / (nx - 1), 2.0 / (ny - 1), 2.0 / (nz - 1)],
                                          [-1, -1, -1],
                                          level)
          GR.selntran(0)
          begin
            color = kvs[:color] || [0.0, 0.5, 0.8]
            color = rgb(color) if color.is_a?(Integer)
            GR3.setbackgroundcolor(1, 1, 1, 0)
            GR3.drawmesh(mesh, 1, [0, 0, 0], [0, 0, 1], [0, 1, 0], color, [1, 1, 1])
            GR3.cameralookat(r * Math.sin(tilt) * Math.sin(rotation),
                             r * Math.cos(tilt), r * Math.sin(tilt) * Math.cos(rotation),
                             0, 0, 0, 0, 1, 0)
            GR3.drawimage(xmin, xmax, ymin, ymax, 500, 500, GR3::DRAWABLE_GKS)
          ensure
            GR3.deletemesh(mesh)
            GR.selntran(1)
          end
        end

        def validate
          raise ArgumentError, "unknown plot type: #{kind}" unless PLOT_KINDS.include?(kind)

          validate_coordinate_lengths(kind)
        end

        def draw
          style.apply
          viewport.apply(kind, kvs[:subplot])
          axes.prepare(kind)
          axes.draw_background(kind)
          style.apply_colormap

          GR.uselinespec(' ')
          args.each do |x, y, z, c, spec|
            next if x&.empty? || y&.empty?

            spec ||= kvs[:spec] || ''
            with_gr_state do
              GR.settransparency(kvs[:alpha]) if kvs.has_key?(:alpha)
              draw_series(kind, x, y, z, c, spec)
            end
          end

          legend.draw if legend.visible?(kind)
        end

        private

        attr_reader :style, :colorbar_component

        def draw_series(kind, x, y, z, c, spec)
          case kind

          when :line
            mask = GR.uselinespec(spec)
            if hasline(mask)
              linewidth = kvs[:linewidth] || 1
              GR.setlinewidth(linewidth)
              if c
                check_point_lengths(x, y, c)
                colors = color_indices(c).map do |index|
                  GR.inqcolor(index.negative? ? GR.inqlinecolorind : index)
                end
                width = (100 * linewidth).round
                GR.gdp(x, y, GR::GDP_DRAW_LINES, colors.flat_map { |color| [width, color] })
              else
                GR.polyline(x, y)
              end
            end
            if hasmarker(mask)
              set_marker_style
              GR.polymarker(x, y)
            end

          when :step, :stairs
            mask = GR.uselinespec(spec)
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
              set_marker_style
              GR.polymarker(x, y)
            end

          when :scatter
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(spec)
            set_marker_style
            if c
              check_point_lengths(x, y, z, c)
              color_indices(c).each_with_index do |index, i|
                next if index.negative?

                GR.setmarkercolorind(index)
                GR.setmarkersize(z[i]) if z
                GR.polymarker([x[i]], [y[i]])
              end
            else
              GR.polymarker(x, y, z)
            end

          when :stem
            check_point_lengths(x, y)
            baseline = stem_baseline(kvs)
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(spec)
            set_marker_style
            GR.setlinewidth(kvs[:linewidth] || 1)
            x.to_a.zip(y.to_a).each do |xi, yi|
              GR.polyline([xi, xi], [baseline, yi])
              GR.polymarker([xi], [yi])
            end
            GR.setlinecolorind(1)
            GR.polyline(kvs[:window][0..1], [baseline, baseline])

          when :bar
            (0...x.length).step(2) do |i|
              GR.setfillcolorind(989)
              GR.setfillintstyle(GR::INTSTYLE_SOLID)
              GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
              GR.setfillcolorind(1)
              GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
              GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
            end

          when :hist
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

          when :polarhist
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
            draw_polar_axes(2)

          when :polarheatmap, :nonuniformpolarheatmap
            h, w = z.shape
            color_range = heatmap_color_range(z)
            z = z.reverse(1) if kvs[:xflip]
            z = z.reverse(0) if kvs[:yflip]
            colors = z.flatten.to_a.map { |value| heatmap_color_index(normalize_heatmap_color(value, color_range)) }
            angles = x.map { |value| polar_angle(value, kvs) * 180 / Math::PI }
            radii = y.map { |value| value / y.last.to_f }
            if kind == :polarheatmap && uniform_edges?(x) && uniform_edges?(y)
              GR.polarcellarray(0, 0, angles.first, angles.last, radii.first, radii.last, w, h, colors)
            else
              GR.nonuniformpolarcellarray(angles, radii, w, h, colors)
            end
            draw_polar_axes
            draw_polar_axes(2)
            colorbar(0.025, range: color_range)

          when :contour, :contourf
            zmin, zmax = kvs[:zrange]
            if scattered_grid_data?(x, y, z)
              x, y, z = GR.gridit(x, y, z, 200, 200)
              zmin, zmax = fix_minmax(*extrema(z))
            end

            # kvs[:zlim] is supposed to be Array or Range
            if kvs.has_key?(:zlim)
              zmin = kvs[:zlim].first if kvs[:zlim].first
              zmax = kvs[:zlim].last if kvs[:zlim].last
            end
            GR.setprojectiontype(0)
            GR.setspace(zmin, zmax, 0, 90)
            levels = kvs[:levels] || 0
            clabels = kvs[:clabels] || false
            if levels.is_a? Integer
              hmin, hmax = GR.adjustrange(zmin, zmax)
              h = linspace(hmin, hmax, levels == 0 ? 21 : levels + 1)
            else
              h = levels
            end
            case kind
            when :contour
              GR._contour_(x, y, h, z, clabels ? 1 : 1000)
            when :contourf
              clines = kvs.has_key?(:clines) ? kvs[:clines] : true
              GR._contourf_(x, y, h, z, if clines
                                          clabels ? 1 : 0
                                        else
                                          -1
                                        end)
            end
            colorbar(0, h.length)

          when :hexbin
            nbins = kvs[:nbins] || 40
            cntmax = GR._hexbin_(x, y, nbins)
            if cntmax > 0
              kvs[:zrange] = [0, cntmax]
              colorbar
            end

          when :heatmap, :nonuniformheatmap
            h, w = z.shape
            cmap = colormap
            color_range = heatmap_color_range(z)
            levels = kvs[:levels] || 256
            levels = levels.length unless levels.is_a?(Integer)
            raise ArgumentError, 'heatmap levels must not be empty' unless levels.positive?

            data = z.flatten.to_a.map { |value| normalize_heatmap_color(value, color_range) }
            if kind == :heatmap && !ENV['GR_SCALE_FACTOR'] && uniform_edges?(x) && uniform_edges?(y)
              rgba = data.map { |v| to_rgba(v, cmap) }
              GR.drawimage(x.first, x.last, y.first, y.last, w, h, rgba)
            else
              colors = data.map { |value| heatmap_color_index(value) }
              GR.nonuniformcellarray(x, y, w, h, colors)
            end
            colorbar(0, levels, range: color_range)

          when :wireframe
            x, y, z = GR.gridit(x, y, z, 50, 50) if scattered_grid_data?(x, y, z)
            GR.setfillcolorind(0)
            GR._surface_(x, y, z, GR::OPTION_FILLED_MESH)
            draw_axes(kind, 2)

          when :surface
            x, y, z = GR.gridit(x, y, z, 200, 200) if scattered_grid_data?(x, y, z)
            if kvs[:accelerate] == false
              GR._surface_(x, y, z, GR::OPTION_COLORED_MESH)
            else
              require 'gr3'
              GR3.clear
              GR3.surface(x, y, z, GR::OPTION_COLORED_MESH)
            end
            draw_axes(kind, 2)
            colorbar(0.05)

          when :volume
            algorithm = kvs[:algorithm] || 0
            w, h, ratio = GR.inqvpsize
            GR.setpicturesizeforvolume((w * ratio).round, (h * ratio).round)
            require 'gr3'
            GR3.clear
            lighting = GR3.getlightparameters
            GR3.setlightparameters(0.8, 0.2, 0.1, 10.0)
            begin
              kvs[:crange] = GR3.volume(c, algorithm)
            ensure
              GR3.setlightparameters(*lighting)
            end
            draw_axes(kind, 2)
            colorbar(0.05, range: kvs[:crange])

          when :plot3
            mask = GR.uselinespec(spec)
            if hasline(mask)
              GR.setlinewidth(kvs[:linewidth] || 1)
              GR.polyline3d(x, y, z)
            end
            if hasmarker(mask)
              set_marker_style
              GR.polymarker3d(x, y, z)
            end
            draw_axes(kind, 2)

          when :scatter3
            GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            GR.uselinespec(spec)
            set_marker_style
            if c
              check_point_lengths(x, y, z, c)
              color_indices(c).each_with_index do |index, i|
                next if index.negative?

                GR.setmarkercolorind(index)
                GR.polymarker3d([x[i]], [y[i]], [z[i]])
              end
            else
              GR.polymarker3d(x, y, z)
            end
            draw_axes(kind, 2)

          when :imshow
            plot_img(z)

          when :isosurface
            plot_iso(z)

          when :polar
            mask = GR.uselinespec(spec)
            plot_polar(x, y, mask)
            draw_polar_axes(2)

          when :trisurf
            GR.trisurface(x, y, z)
            draw_axes(kind, 2)
            colorbar(0.05)

          when :tricont
            zmin, zmax = kvs[:zrange]
            levels = linspace(zmin, zmax, 20)
            GR.tricontour(x, y, z, levels)
            colorbar

          when :shade
            xform = kvs[:xform] || 5
            if [x, y].any? { |values| values.respond_to?(:isnan) ? values.isnan.any? : values.any? { |v| v.is_a?(Float) && v.nan? } }
              GR.shadelines(x, y, xform: xform)
            else
              GR.shadepoints(x, y, xform: xform)
            end
          end
        end

        def set_marker_style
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

        def validate_coordinate_lengths(kind)
          return unless %i[step stairs polar].include?(kind)

          args.each do |x, y|
            unless x.respond_to?(:length) && y.respond_to?(:length)
              raise ArgumentError, "#{kind} requires two coordinate sequences"
            end
            check_point_lengths(x, y)
          end
        end

        def check_point_lengths(*coordinates)
          GRCommons::GRCommonUtils.equal_length(*coordinates.compact)
        end

        def color_indices(values)
          cmin, cmax = kvs[:crange]
          values.map { |value| heatmap_color_index(normalize_color(value, cmin, cmax)) }
        end

        def heatmap_color_range(z)
          log = kvs[:scale] & GR::OPTION_Z_LOG != 0
          data_range = log ? extrema(z, positive: true) : kvs[:crange]
          min, max = data_range
          limits = kvs[:clim] if log
          axis_range(min, max, limits, positive: log)
        end

        def normalize_heatmap_color(value, range)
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
