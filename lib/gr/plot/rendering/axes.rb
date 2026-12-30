# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Axes
        include Coordinates
        include Drawing

        def initialize(geometries, options, viewport)
          @geometries = geometries
          @kvs = options
          @viewport = viewport
        end

        def prepare(kind)
          if kvs[:ax] && kvs[:window]
            set_color_range(kind, kvs[:crange])
            apply_window(kind)
          else
            set_window(kind)
          end
        end

        def draw_background(kind)
          return if kvs[:ax]

          if %i[polar polarhist].include?(kind)
            draw_polar_axes
          elsif !%i[imshow isosurface].include?(kind) && !POLAR_HEATMAP_KINDS.include?(kind)
            draw_axes(kind)
          end
        end

        def draw_foreground(kind)
          if THREE_DIMENSIONAL_KINDS.include?(kind)
            draw_axes(kind, 2)
          elsif POLAR_KINDS.include?(kind)
            draw_polar_axes if POLAR_HEATMAP_KINDS.include?(kind)
            draw_polar_axes(2)
          elsif kind == :isosurface && kvs.key?(:title) && !kvs[:ax]
            xmin, xmax, ymin, ymax = viewport.inner
            charheight = [0.018 * Math.hypot(xmax - xmin, ymax - ymin), 0.012].max
            draw_title(charheight)
          end
        end

        def set_window(kind)
          kvs[:scale] = 0
          unless POLAR_KINDS.include?(kind)
            AXIS_SCALE_OPTIONS.each do |axis, (log, flip)|
              kvs[:scale] |= log if kvs[:"#{axis}log"]
              kvs[:scale] |= flip if kvs[:"#{axis}flip"]
            end
          end

          compute_ranges(kind)
          if kvs[:panzoom]
            xmin, xmax, ymin, ymax = GR.panzoom(*kvs[:panzoom])
            kvs[:xrange] = [xmin, xmax]
            kvs[:yrange] = [ymin, ymax]
          end

          three_dimensional = THREE_DIMENSIONAL_KINDS.include?(kind)
          major_count = three_dimensional || POLAR_KINDS.include?(kind) ? 2 : 5
          adjust = !kvs[:panzoom] && !HEATMAP_KINDS.include?(kind)
          xmin, xmax = kvs[:xrange]
          ymin, ymax = kvs[:yrange]
          if kind == :hist && kvs[:horizontal] && !kvs[:xlim]&.first
            xmin = kvs[:xlog] ? 1 : 0
          elsif kind == :hist && !kvs[:horizontal] && !kvs[:ylim]&.first
            ymin = kvs[:ylog] ? 1 : 0
          elsif (kind == :polarhist || POLAR_HEATMAP_KINDS.include?(kind)) && !kvs[:ylim]&.first
            ymin = 0
          end

          xmin, xmax = configure_axis(:x, [xmin, xmax], major_count, adjust: adjust)
          ymin, ymax = configure_axis(:y, [ymin, ymax], major_count, adjust: adjust)
          configure_axis(:z, kvs[:zrange], major_count, adjust: true) if three_dimensional
          kvs[:window] = xmin, xmax, ymin, ymax
          apply_window(kind)
        end

        def apply_window(kind)
          xmin, xmax, ymin, ymax = kvs[:window]
          GR.setscale(0)
          if POLAR_KINDS.include?(kind)
            GR.setwindow(-1, 1, -1, 1)
            GR.setclipregion(GR::REGION_ELLIPSE)
          else
            GR.setwindow(xmin, xmax, ymin, ymax)
            GR.setclipregion(GR::REGION_RECTANGLE)
          end
          if THREE_DIMENSIONAL_KINDS.include?(kind)
            zrange = kvs[:zaxis]&.at(1)&.minmax || kvs[:zrange]
            rotation = kvs[:rotation] || 40
            tilt = kvs[:tilt] || 60
            GR.setwindow3d(xmin, xmax, ymin, ymax, *zrange)
            GR.setspace3d(-rotation, tilt, 30, 0)
          end
          GR.setscale(kvs[:scale])
        end

        def draw_axes(kind, pass = 1)
          return if kvs[:ax]

          three_dimensional = THREE_DIMENSIONAL_KINDS.include?(kind)
          drawgrid = kvs.fetch(:grid, true)
          return if three_dimensional && pass == 1 && !drawgrid

          viewport = @viewport.inner
          vp = @viewport.outer
          xtick, xorg, majorx = kvs[:xaxis]
          ytick, yorg, majory = kvs[:yaxis]
          xtick = 10 if kvs[:scale] & GR::OPTION_X_LOG != 0
          ytick = 10 if kvs[:scale] & GR::OPTION_Y_LOG != 0
          GR.setlinecolorind(1)
          diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
          GR.setlinewidth(1)
          ticksize = 0.0075 * diag
          if three_dimensional
            charheight = [0.024 * diag, 0.012].max
            GR.setcharheight(charheight)
            ztick, zorg, majorz = kvs[:zaxis]
            rotation = kvs[:rotation] || 40
            tilt = kvs[:tilt] || 60
            zi = tilt >= 0 && tilt <= 90 ? 0 : 1 # Julia: 1-based index -> Ruby: 0-based index
            xlabel = (kvs[:xlabel] || '').to_s
            ylabel = (kvs[:ylabel] || '').to_s
            zlabel = (kvs[:zlabel] || '').to_s
            GR.setcharheight(charheight * 1.5)
            GR.settitles3d(xlabel, ylabel, zlabel)
            GR.setcharheight(charheight)
            if pass == 1
              if rotation >= 0 && rotation < 90
                GR.grid3d(xtick, 0, ztick, xorg[0], yorg[1], zorg[zi], 2, 0, 2)
                GR.grid3d(0, ytick, 0, xorg[0], yorg[1], zorg[zi], 0, 2, 0)
              elsif rotation >= 90 && rotation < 180
                GR.grid3d(xtick, 0, ztick, xorg[1], yorg[1], zorg[zi], 2, 0, 2)
                GR.grid3d(0, ytick, 0, xorg[1], yorg[1], zorg[zi], 0, 2, 0)
              elsif rotation >= 180 && rotation < 270
                GR.grid3d(xtick, 0, ztick, xorg[1], yorg[0], zorg[zi], 2, 0, 2)
                GR.grid3d(0, ytick, 0, xorg[1], yorg[0], zorg[zi], 0, 2, 0)
              else
                GR.grid3d(xtick, 0, ztick, xorg[0], yorg[0], zorg[0], 2, 0, 2)
                GR.grid3d(0, ytick, 0, xorg[0], yorg[0], zorg[zi], 0, 2, 0)
              end
            elsif rotation >= 0 && rotation < 90
              GR.axes3d(xtick, 0, ztick, xorg[0], yorg[0], zorg[zi], majorx, 0, majorz, -ticksize)
              GR.axes3d(0, ytick, 0, xorg[1], yorg[0], zorg[zi], 0, majory, 0, ticksize)
            elsif rotation >= 90 && rotation < 180
              GR.axes3d(0, 0, ztick, xorg[0], yorg[1], zorg[zi], 0, 0, majorz, -ticksize)
              GR.axes3d(xtick, ytick, 0, xorg[0], yorg[0], zorg[zi], majorx, majory, 0, -ticksize)
            elsif rotation >= 180 && rotation < 270
              GR.axes3d(xtick, 0, ztick, xorg[1], yorg[1], zorg[zi], majorx, 0, majorz, ticksize)
              GR.axes3d(0, ytick, 0, xorg[0], yorg[0], zorg[zi], 0, majory, 0, -ticksize)
            else
              GR.axes3d(0, 0, ztick, xorg[1], yorg[0], zorg[zi], 0, 0, majorz, -ticksize)
              GR.axes3d(xtick, ytick, 0, xorg[1], yorg[1], zorg[zi], majorx, majory, 0, ticksize)
            end
          else
            charheight = [0.018 * diag, 0.012].max
            GR.setcharheight(charheight)
            if %i[heatmap nonuniformheatmap shade contourf].include?(kind)
              ticksize = -ticksize
              drawgrid = false if kind == :shade
            end
            if kvs[:xticklabels] || kvs[:yticklabels]
              GR.grid(xtick, ytick, xorg[0], yorg[0], majorx, majory) if drawgrid
              fx = tick_label_callback(kvs[:xticklabels])
              fy = tick_label_callback(kvs[:yticklabels])
              GR.axeslbl(xtick, ytick, xorg[0], yorg[0], majorx, majory, ticksize, fx, fy)
            elsif axis_objects_supported?
              x_axis = GR.axis('X', tick: xtick, org: xorg[0], major_count: majorx, tick_size: ticksize)
              y_axis = GR.axis('Y', tick: ytick, org: yorg[0], major_count: majory, tick_size: ticksize)
              options = GR::AXES_SIMPLE_AXES | GR::AXES_TWIN_AXES
              options |= GR::AXES_WITH_GRID if drawgrid
              GR.drawaxes(x_axis, y_axis, options)
            else
              GR.grid(xtick, ytick, xorg[0], yorg[0], majorx, majory) if drawgrid
              GR.axes(xtick, ytick, xorg[0], yorg[0], majorx, majory, ticksize)
              GR.axes(xtick, ytick, xorg[1], yorg[1], -majorx.abs, -majory.abs, -ticksize)
            end
          end

          draw_title(charheight) if !three_dimensional || pass == 2
          return if three_dimensional

          if kvs.has_key?(:xlabel)
            GR.savestate
            GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_BOTTOM)
            text(0.5 * (viewport[0] + viewport[1]), vp[2] + 0.5 * charheight, kvs[:xlabel].to_s)
            GR.restorestate
          end
          return unless kvs.has_key?(:ylabel)

          GR.savestate
          GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
          GR.setcharup(-1, 0)
          text(vp[0] + 0.5 * charheight, 0.5 * (viewport[2] + viewport[3]), kvs[:ylabel].to_s)
          GR.restorestate
        end

        def draw_polar_axes(pass = 1)
          return if kvs[:ax]

          viewport = @viewport.inner
          vp = @viewport.outer
          diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
          charheight = [0.018 * diag, 0.012].max

          window = kvs[:window]
          rmin = window[2]
          rmax = window[3]

          GR.savestate
          GR.setcharheight(charheight)
          GR.setlinetype(GR::LINETYPE_SOLID)

          tick = auto_tick(rmin, rmax)
          n = ((rmax - rmin) / tick).truncate
          if n <= 4
            tick /= 2.0
          end

          first_tick = (rmin / tick).ceil
          last_tick = (rmax / tick).floor
          if pass == 1
            GR.selntran(1)
            if kvs.fetch(:grid, true)
              (first_tick..last_tick).each do |i|
                r = (i * tick - rmin) / (rmax - rmin)
                next unless r > 0 && r < 1

                GR.setlinecolorind(i.even? ? 88 : 90)
                GR.drawarc(-r, r, -r, r, 0, 360)
              end
            end
            GR.setclip(0)
            GR.setlinecolorind(88)
            GR.drawarc(-1, 1, -1, 1, 0, 360)

            GR.setclip(1)
            0.step(by: 45, to: 315) do |alpha|
              angle = polar_angle(alpha * Math::PI / 180, kvs)
              sinf = Math.sin(angle)
              cosf = Math.cos(angle)
              GR.polyline([cosf, 0], [sinf, 0]) if kvs.fetch(:grid, true)
              GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_HALF)
              x, y = GR.wctondc(1.1 * cosf, 1.1 * sinf)
              GR.textext(x, y, "#{alpha}^o")
            end

            if kvs.has_key?(:title)
              GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
              text(0.5 * (viewport[0] + viewport[1]), vp[3] - 0.02, kvs[:title].to_s)
            end
          end

          if pass == 2
            fmt = GR.getformat(first_tick * tick, rmin, rmax, tick, 2)
            GR.settextalign(GR::TEXT_HALIGN_LEFT, GR::TEXT_VALIGN_HALF)
            (first_tick..last_tick).each do |i|
              next unless i.even?

              value = i * tick
              r = (value - rmin) / (rmax - rmin)
              x, y = GR.wctondc(0.05, r)
              GR.text(x, y, GR.ftoa(value, fmt))
            end
          end

          GR.restorestate
        end

        def compute_ranges(kind)
          xmin = ymin = zmin = Float::INFINITY
          xmax = ymax = zmax = -Float::INFINITY
          scale = kvs[:scale] || 0
          geometries.each do |geometry|
            x, y, z = geometry.x, geometry.y, geometry.z
            if x
              x0, x1 = extrema(x, positive: scale & GR::OPTION_X_LOG != 0)
              xmin = [x0, xmin].min
              xmax = [x1, xmax].max
            elsif %i[volume isosurface].include?(kind)
              xmin = -1
              xmax = 1
            else
              xmin = 0
              xmax = 1
            end
            if y
              y0, y1 = extrema(y, positive: scale & GR::OPTION_Y_LOG != 0)
              ymin = [y0, ymin].min
              ymax = [y1, ymax].max
            elsif %i[volume isosurface].include?(kind)
              ymin = -1
              ymax = 1
            else
              ymin = 0
              ymax = 1
            end
            z = nil if kind == :imshow && z.is_a?(String)
            if z
              z0, z1 = extrema(z, positive: scale & GR::OPTION_Z_LOG != 0)
              zmin = [z0, zmin].min
              zmax = [z1, zmax].max
            elsif %i[volume isosurface].include?(kind)
              zmin = -1
              zmax = 1
            else
              zmin = 0
              zmax = 1
            end
          end
          if kind == :stem
            baseline = stem_baseline(kvs)
            ymin = [ymin, baseline].min
            ymax = [ymax, baseline].max
          end
          xmin, xmax = axis_range(xmin, xmax, kvs[:xlim], positive: scale & GR::OPTION_X_LOG != 0)
          ymin, ymax = axis_range(ymin, ymax, kvs[:ylim], positive: scale & GR::OPTION_Y_LOG != 0)
          zmin, zmax = axis_range(zmin, zmax, kvs[:zlim], positive: scale & GR::OPTION_Z_LOG != 0)

          # kvs[:xlim], kvs[:ylim], kvs[:zlim] is supposed to be Array or Range
          kvs[:xrange] = [xmin, xmax]
          kvs[:yrange] = [ymin, ymax]
          kvs[:zrange] = [zmin, zmax]

          set_color_range(kind)
        end

        private

        attr_reader :geometries, :kvs, :viewport

        def draw_title(charheight)
          return unless kvs.key?(:title)

          xmin, xmax = viewport.inner
          with_gr_state do
            GR.setcharheight(charheight)
            GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
            text(0.5 * (xmin + xmax), viewport.outer[3], kvs[:title])
          end
        end

        def set_color_range(kind, inherited = nil)
          if inherited&.all?(&:finite?) && inherited.first <= inherited.last
            cmin, cmax = inherited
          else
            cmin = Float::INFINITY
            cmax = -Float::INFINITY
            geometries.each do |geometry|
              values = geometry.c || geometry.z
              next if values.nil? || (kind == :imshow && values.is_a?(String))

              min, max = extrema(values)
              cmin = [cmin, min].min
              cmax = [cmax, max].max
            end
          end
          limits = kvs[:clim]
          kvs[:crange] = [limits&.first || cmin, limits&.last || cmax]
        end

        def configure_axis(axis, range, major_count, adjust:)
          min, max = range
          log_option, flip_option = AXIS_SCALE_OPTIONS.fetch(axis)
          scale = kvs[:scale]
          if scale & log_option == 0
            min, max = GR.adjustlimits(min, max) if adjust && !kvs[:"#{axis}lim"]
            tick = kvs[:"#{axis}ticks"]
            tick = [tick, major_count] if tick.is_a?(Numeric)
            tick_size, count = tick || [auto_tick(min, max) / major_count, major_count]
          else
            tick_size = count = 1
          end
          origin = scale & flip_option == 0 ? [min, max] : [max, min]
          kvs[:"#{axis}axis"] = [tick_size, origin, count]
          [min, max]
        end

        def tick_label_callback(labels)
          GRCommons::Fiddley::Function.new(:void, %i[double double string double]) do |x, y, formatted, value|
            label = formatted
            if labels
              index = value.round - 1
              label = index.between?(0, labels.length - 1) ? labels[index].to_s : ''
            end
            GR.textext(x, y, label.to_s)
          end
        end
      end
    end
  end
end
