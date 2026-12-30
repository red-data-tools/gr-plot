# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Workstation
        attr_reader :ratio

        def initialize(options)
          @options = options
        end

        def apply
          mwidth, mheight, width, height = GR.inqdspsize
          w, h = pixel_size(mwidth, mheight, width, height)
          @landscape = w > h
          if @landscape
            @ratio = w / h.to_f
            msize = mwidth * w / width
            GR.setwsviewport(0, msize, 0, msize / ratio)
            GR.setwswindow(0, 1, 0, 1 / ratio)
          else
            @ratio = h / w.to_f
            msize = mheight * h / height
            GR.setwsviewport(0, msize / ratio, 0, msize)
            GR.setwswindow(0, 1 / ratio, 0, 1)
          end
        end

        def subplot_bounds(subplot)
          xmin, xmax, ymin, ymax = subplot.map(&:to_f)
          if @landscape
            [xmin, xmax, ymin / ratio, ymax / ratio]
          else
            [xmin / ratio, xmax / ratio, ymin, ymax]
          end
        end

        private

        def pixel_size(mwidth, mheight, width, height)
          if @options.has_key?(:figsize)
            w, h = @options[:figsize]
            return [width * w / mwidth, height * h / mheight] if w < 2 && h < 2

            return [w, h]
          end

          dpi = @options[:dpi] || (width / mwidth * 0.0254).round
          size = @options.fetch(:size, [600, 450])
          dpi > 200 ? size.map { |dimension| dimension * dpi / 100.0 } : size
        end
      end
    end
  end
end
