# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Figure
        attr_reader :plots

        def initialize(plots)
          @plots = plots
        end

        def draw
          plots.each do |plot|
            plot.validate
            GR.clearws if plot.kvs[:clear]
            plot.draw
            GR.updatews if plot.kvs[:update]
          end
        end

        def save(filename)
          GR.beginprint(filename)
          begin
            draw
          ensure
            GR.endprint
          end
        end
      end
    end
  end
end
