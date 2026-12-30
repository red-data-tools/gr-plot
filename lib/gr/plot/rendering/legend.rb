# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Legend
        include Drawing

        def initialize(geometries, options, viewport)
          @geometries = geometries
          @kvs = options
          @viewport = viewport
        end

        def visible?(kind)
          LEGEND_KINDS.include?(kind) && kvs[:labels] && !kvs[:labels].empty?
        end

        def outside?(kind)
          LEGEND_KINDS.include?(kind) && kvs[:labels] && [11, 12, 13].include?(kvs[:location])
        end

        def draw
          w, h = dimensions
          viewport = @viewport.inner
          location = kvs[:location] || 1
          GR.savestate
          GR.selntran 0
          GR.setscale 0
          px = case location
               when 11, 12, 13
                 viewport[1] + 0.11
               when 8, 9, 10
                 0.5 * (viewport[0] + viewport[1] - w + 0.05)
               when 2, 3, 6
                 viewport[0] + 0.11
               else
                 viewport[1] - 0.05 - w
               end
          py = case location
               when 5, 6, 7, 10, 12
                 0.5 * (viewport[2] + viewport[3] + h - 0.03)
               when 13
                 viewport[2] + h
               when 3, 4, 8
                 viewport[2] + h + 0.03
               when 11
                 viewport[3] - 0.03
               else
                 viewport[3] - 0.06
               end
          GR.setfillintstyle(GR::INTSTYLE_SOLID)
          GR.setfillcolorind(0)
          GR.fillrect(px - 0.08, px + w + 0.02, py + 0.03, py - h)
          GR.setlinetype(GR::LINETYPE_SOLID)
          GR.setlinecolorind(1)
          GR.setlinewidth(1)
          GR.drawrect(px - 0.08, px + w + 0.02, py + 0.03, py - h)
          GR.uselinespec(' ')
          geometries.first(kvs[:labels].length).zip(kvs[:labels]).each do |geometry, label|
            kind = geometry.kind
            label = label.to_s
            _tbx, tby = inqtext(0, 0, label)
            dy = [(tby[2] - tby[0]) - 0.03, 0].max
            py -= 0.5 * dy

            GR.savestate
            if %i[scatter stem].include?(kind)
              GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
            end
            mask = GR.uselinespec(geometry.spec || kvs[:spec] || '')
            GR.polyline([px - 0.07, px - 0.01], [py, py]) if kind != :scatter && hasline(mask)
            if %i[scatter stem].include?(kind) || hasmarker(mask)
              GR.polymarker([px - 0.06, px - 0.02], [py, py])
            end
            GR.restorestate
            GR.settextalign(GR::TEXT_HALIGN_LEFT, GR::TEXT_VALIGN_HALF)
            text(px, py, label)
            py -= 0.5 * dy + 0.03
          end
          GR.selntran(1)
          GR.restorestate
        end

        def dimensions
          scale = GR.inqscale
          GR.selntran(0)
          GR.setscale(0)
          w = 0
          h = 0
          kvs[:labels].each do |label|
            label = label.to_s
            tbx, tby = inqtext(0, 0, label)
            w = [w, tbx[2] - tbx[0]].max
            h += [tby[2] - tby[0], 0.03].max
          end
          GR.setscale(scale)
          GR.selntran(1)
          [w, h]
        end

        private

        attr_reader :geometries, :kvs
      end
    end
  end
end
