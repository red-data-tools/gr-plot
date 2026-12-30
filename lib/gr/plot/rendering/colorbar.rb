# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Colorbar
        include Coordinates
        include Drawing

        def initialize(options, viewport)
          @kvs = options
          @viewport = viewport
        end

        def draw_for(kind, data)
          offset = if %i[surface trisurf volume].include?(kind)
                     0.05
                   elsif POLAR_HEATMAP_KINDS.include?(kind)
                     0.025
                   else
                     0
                   end
          draw(offset, data.levels || 256, range: data.range || kvs[:zrange])
        end

        def draw(off = 0, colors = 256, range: kvs[:zrange])
          with_gr_state do
            viewport = @viewport.inner
            log = kvs[:scale] & GR::OPTION_Z_LOG != 0
            zmin, zmax = axis_range(*range, nil, positive: log)
            options = log ? GR::OPTION_Y_LOG : 0
            options |= GR::OPTION_FLIP_Y if kvs[:zflip]
            GR.setscale(0)
            GR.setwindow(0, 1, zmin, zmax)
            GR.setscale(options)
            GR.setclipregion(GR::REGION_RECTANGLE)
            GR.setviewport(viewport[1] + 0.02 + off, viewport[1] + 0.05 + off,
                           viewport[2], viewport[3])
            l = linspace(0, 1, colors).map { |i| (1000 + i * 255).round }
            GR.setscale(options & ~GR::OPTION_Y_LOG)
            GR.cellarray(0, 1, zmin, zmax, 1, colors, l.reverse)
            GR.setscale(options)
            GR.setlinecolorind(1)
            diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
            charheight = [0.016 * diag, 0.012].max
            GR.setcharheight(charheight)
            ztick = log ? 2 : auto_tick(zmin, zmax)
            if axis_objects_supported?
              y_axis = GR.axis('Y', position: 1, tick: ztick, org: zmin, major_count: 1, tick_size: 0.005)
              GR.drawaxis(y_axis)
            else
              GR.axes(0, ztick, 1, zmin, 0, 1, 0.005)
            end
          end
        end

        private

        attr_reader :kvs
      end
    end
  end
end
