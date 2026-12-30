# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Figure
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
