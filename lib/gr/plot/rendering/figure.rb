# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Figure
        # File types accepted by GR's beginprint workstation selection.
        PRINT_FORMATS = %w[bmp eps gif jpeg jpg mem mov mp4 ogg pdf pgf png ppm ps svg tif tiff webm wmf].freeze
        private_constant :PRINT_FORMATS

        attr_reader :plots

        def initialize(plots)
          @plots = plots
        end

        def draw(update: true)
          plots.each do |plot|
            plot.validate
            GR.clearws if plot.kvs[:clear]
            plot.draw(Workstation.new(plot.kvs))
            GR.updatews if update && plot.kvs[:update]
          end
        end

        def save(filename)
          filename = File.path(filename)
          _, separator, extension = filename.rpartition('.')
          if !separator.empty? && !PRINT_FORMATS.include?(extension.downcase)
            raise ArgumentError, "unsupported figure format: .#{extension}"
          end

          GR.beginprint(filename)
          begin
            # Updating a print workstation finishes its current page.
            draw(update: false)
            GR.updatews unless plots.empty?
            plots
          ensure
            GR.endprint
          end
        end
      end
    end
  end
end
