# frozen_string_literal: true

require 'gr'
require 'forwardable'

module GR
  class Plot
    module Rendering
      PLOT_KINDS = %i[
        line
        step
        stairs
        scatter
        stem
        bar
        hist
        contour
        contourf
        hexbin
        heatmap
        nonuniformheatmap
        wireframe
        surface
        plot3
        scatter3
        imshow
        isosurface
        polar
        polarhist
        polarheatmap
        nonuniformpolarheatmap
        trisurf
        tricont
        shade
        volume
      ].freeze

      THREE_DIMENSIONAL_KINDS = %i[wireframe surface plot3 scatter3 trisurf volume].freeze
      POLAR_HEATMAP_KINDS = %i[polarheatmap nonuniformpolarheatmap].freeze
      POLAR_KINDS = (%i[polar polarhist] + POLAR_HEATMAP_KINDS).freeze
      HEATMAP_KINDS = (%i[heatmap nonuniformheatmap] + POLAR_HEATMAP_KINDS).freeze
      LEGEND_KINDS = %i[line step stairs scatter stem].freeze
      COLORBAR_KINDS = (%i[contour contourf tricont hexbin surface trisurf volume] + HEATMAP_KINDS).freeze

      AXIS_SCALE_OPTIONS = {
        x: [GR::OPTION_X_LOG, GR::OPTION_FLIP_X],
        y: [GR::OPTION_Y_LOG, GR::OPTION_FLIP_Y],
        z: [GR::OPTION_Z_LOG, GR::OPTION_FLIP_Z]
      }.freeze

      private_constant :THREE_DIMENSIONAL_KINDS, :POLAR_HEATMAP_KINDS, :POLAR_KINDS,
                       :HEATMAP_KINDS, :LEGEND_KINDS, :COLORBAR_KINDS, :AXIS_SCALE_OPTIONS
    end
  end
end

require_relative 'rendering/coordinates'
require_relative 'rendering/grid'
require_relative 'rendering/drawing'
require_relative 'rendering/style'
require_relative 'rendering/workstation'
require_relative 'rendering/viewport'
require_relative 'rendering/axes'
require_relative 'rendering/legend'
require_relative 'rendering/colorbar'
require_relative 'rendering/geometries/curves'
require_relative 'rendering/geometries/bars'
require_relative 'rendering/geometries/fields'
require_relative 'rendering/geometries/images'
require_relative 'rendering/geometries/volumes'
require_relative 'rendering/geometry'
require_relative 'rendering/plot_object'
require_relative 'rendering/figure'
