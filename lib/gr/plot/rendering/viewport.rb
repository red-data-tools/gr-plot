# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Viewport
        attr_reader :inner, :outer

        def initialize(options, workstation, legend)
          @kvs = options
          @workstation = workstation
          @legend = legend
        end

        def apply(kind, subplot)
          workstation.apply
          vp = workstation.subplot_bounds(subplot)

          if THREE_DIMENSIONAL_KINDS.include?(kind)
            extent = [vp[1] - vp[0], vp[3] - vp[2]].min
            vp1 = 0.5 * (vp[0] + vp[1] - extent)
            vp2 = 0.5 * (vp[0] + vp[1] + extent)
            vp3 = 0.5 * (vp[2] + vp[3] - extent)
            vp4 = 0.5 * (vp[2] + vp[3] + extent)
          else
            vp1, vp2, vp3, vp4 = vp
          end

          left_margin = kvs.has_key?(:ylabel) ? 0.05 : 0
          right_margin = if COLORBAR_KINDS.include?(kind)
                           (vp2 - vp1) * 0.1
                         else
                           0
                         end
          bottom_margin = kvs.has_key?(:xlabel) ? 0.05 : 0
          top_margin = kvs.has_key?(:title) ? 0.075 : 0

          viewport = [vp1 + (0.075 + left_margin) * (vp2 - vp1),
                      vp1 + (0.95 - right_margin) * (vp2 - vp1),
                      vp3 + (0.075 + bottom_margin) * (vp4 - vp3),
                      vp3 + (0.975 - top_margin) * (vp4 - vp3)]

          if legend.outside?(kind)
            width, = legend.dimensions
            viewport[1] -= width + 0.1
          end

          if POLAR_KINDS.include?(kind)
            xmin, xmax, ymin, ymax = viewport
            xcenter = 0.5 * (xmin + xmax)
            ycenter = 0.5 * (ymin + ymax)
            r = 0.45 * [xmax - xmin, ymax - ymin].min
            if kvs.has_key?(:title)
              r *= 0.975
              ycenter -= 0.025 * r
            end
            viewport[0] = xcenter - r
            viewport[1] = xcenter + r
            viewport[2] = ycenter - r
            viewport[3] = ycenter + r
          end

          viewport = kvs[:viewport] if kvs[:ax] && kvs[:window] && kvs[:viewport]
          GR.setviewport(*viewport)

          @inner = kvs[:viewport] = viewport
          @outer = kvs[:vp] = vp
          kvs[:ratio] = workstation.ratio

          return unless kvs[:backgroundcolor]

          GR.savestate
          GR.selntran(0)
          GR.setfillintstyle(GR::INTSTYLE_SOLID)
          GR.setfillcolorind(kvs[:backgroundcolor])
          GR.fillrect(*vp)
          GR.selntran(1)
          GR.restorestate
        end

        private

        attr_reader :kvs, :workstation, :legend
      end
    end
  end
end
