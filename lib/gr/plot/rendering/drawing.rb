# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Drawing
        private

        def with_gr_state
          GR.savestate
          begin
            yield
          ensure
            GR.restorestate
          end
        end

        def axis_objects_supported?
          # The older Ruby wrapper uses the previous native axis struct ABI.
          GR.respond_to?(:drawaxis) && GR.method(:drawaxis).arity == 1
        end

        def text(x, y, s)
          s = s.to_s
          if s.length >= 2 && s[0] == '$' && s[-1] == '$'
            GR.mathtex(x, y, s[1..-2])
          elsif s.include?('\\') || s.include?('_') || s.include?('^')
            GR.textext(x, y, s)
          else
            GR.text(x, y, s)
          end
        end

        def inqtext(x, y, s)
          s = s.to_s
          if s.length >= 2 && s[0] == '$' && s[-1] == '$'
            GR.inqmathtex(x, y, s[1..-2])
          elsif s.include?('\\') || s.include?('_') || s.include?('^')
            GR.inqtextext(x, y, s)
          else
            GR.inqtext(x, y, s)
          end
        end

        def hasline(mask)
          mask == 0x00 || (mask & 0x01 != 0)
        end

        def hasmarker(mask)
          mask & 0x02 != 0
        end
      end
    end
  end
end
