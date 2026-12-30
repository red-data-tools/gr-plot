# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class PlotObject
        extend Forwardable

        attr_reader :kind, :kvs, :geometries, :axes, :viewport, :legend

        def_delegator :legend, :draw, :draw_legend
        def_delegator :colorbar_component, :draw, :colorbar
        def_delegators :axes, :set_window, :apply_window, :draw_axes, :draw_polar_axes

        def initialize(kind:, geometries:, options: {}, scheme: 0)
          @kind = kind
          @geometries = geometries
          @kvs = options
          @style = Style.new(options, scheme)
          @viewport = Viewport.new(options)
          @axes = Axes.new(geometries, options, viewport)
          @legend = Legend.new(geometries, options, viewport)
          @colorbar_component = Colorbar.new(options, viewport)
        end

        def validate
          raise ArgumentError, "unknown plot type: #{kind}" unless PLOT_KINDS.include?(kind)

          geometries.each(&:validate)
        end

        def set_viewport(kind, subplot, workstation = Workstation.new(kvs))
          has_colorbar = COLORBAR_KINDS.include?(kind) ||
                         geometries.any? { |geometry| COLORBAR_KINDS.include?(geometry.kind) }
          viewport.apply(kind, subplot, workstation, legend, colorbar: has_colorbar)
        end

        def draw(workstation)
          style.apply
          set_viewport(kind, kvs.fetch(:subplot, [0, 1, 0, 1]), workstation)
          axes.prepare(kind)
          axes.draw_background(kind)
          style.apply_colormap

          GR.uselinespec(' ')
          three_dimensional = THREE_DIMENSIONAL_KINDS.include?(kind)
          foreground_index = geometries.rindex(&:drawable?) if three_dimensional
          geometries.each_with_index do |geometry, index|
            geometry.draw(kvs) do |color_data|
              kvs[color_data.range_key] = color_data.range if color_data&.range_key
              axes.draw_foreground(kind) if !three_dimensional || index == foreground_index
              colorbar_component.draw_for(geometry.kind, color_data) if color_data
            end
          end
          axes.draw_foreground(kind) if three_dimensional && foreground_index.nil?

          legend.draw if legend.visible?(kind)
        end

        private

        attr_reader :style, :colorbar_component
      end
    end
  end
end
