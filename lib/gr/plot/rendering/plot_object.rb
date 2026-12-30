# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class PlotObject
        extend Forwardable

        attr_reader :kind, :kvs, :geometries, :axes, :viewport, :legend

        def_delegator :viewport, :apply, :set_viewport
        def_delegator :legend, :draw, :draw_legend
        def_delegator :colorbar_component, :draw, :colorbar
        def_delegators :axes, :set_window, :apply_window, :draw_axes, :draw_polar_axes

        def initialize(kind:, geometries:, options:, scheme: 0)
          @kind = kind
          @geometries = geometries
          @kvs = options
          @style = Style.new(options, scheme)
          @axes = Axes.new(geometries, options)
          @legend = Legend.new(geometries, options)
          @viewport = Viewport.new(options, Workstation.new(options), legend)
          @colorbar_component = Colorbar.new(options)
        end

        def validate
          raise ArgumentError, "unknown plot type: #{kind}" unless PLOT_KINDS.include?(kind)

          geometries.each(&:validate)
        end

        def draw
          style.apply
          viewport.apply(kind, kvs[:subplot])
          axes.prepare(kind)
          axes.draw_background(kind)
          style.apply_colormap

          GR.uselinespec(' ')
          geometries.each do |geometry|
            geometry.draw(kvs) do |color_data|
              kvs[color_data.range_key] = color_data.range if color_data&.range_key
              axes.draw_foreground(kind)
              colorbar_component.draw_for(geometry.kind, color_data) if color_data
            end
          end

          legend.draw if legend.visible?(kind)
        end

        private

        attr_reader :style, :colorbar_component
      end
    end
  end
end
