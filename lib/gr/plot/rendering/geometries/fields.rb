# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Geometries
        module Fields
          private

          def draw_contour(kvs)
            x, y, z = self.x, self.y, self.z
            zmin, zmax = kvs[:zrange]
            if scattered_grid_data?(x, y, z)
              x, y, z = GR.gridit(x, y, z, 200, 200)
              zmin, zmax = fix_minmax(*extrema(z))
            elsif z.is_a?(Array)
              z = z.flatten
            end

            # kvs[:zlim] is supposed to be Array or Range
            if kvs.has_key?(:zlim)
              zmin = kvs[:zlim].first if kvs[:zlim].first
              zmax = kvs[:zlim].last if kvs[:zlim].last
            end
            GR.setprojectiontype(0)
            GR.setspace(zmin, zmax, 0, 90)
            levels = kvs[:levels] || 0
            clabels = kvs[:clabels] || false
            if levels.is_a? Integer
              hmin, hmax = GR.adjustrange(zmin, zmax)
              h = linspace(hmin, hmax, levels == 0 ? 21 : levels + 1)
            else
              h = levels
            end
            case kind
            when :contour
              GR._contour_(x, y, h, z, clabels ? 1 : 1000)
            when :contourf
              clines = kvs.has_key?(:clines) ? kvs[:clines] : true
              GR._contourf_(x, y, h, z, if clines
                                          clabels ? 1 : 0
                                        else
                                          -1
                                        end)
            end
            Geometry::ColorData.new(levels: h.length)
          end

          def draw_hexbin(kvs)
            nbins = kvs[:nbins] || 40
            cntmax = GR._hexbin_(x, y, nbins)
            if cntmax > 0
              Geometry::ColorData.new(range: [0, cntmax], range_key: :zrange)
            end
          end

          def draw_wireframe(_options)
            x, y, z = self.x, self.y, self.z
            x, y, z = GR.gridit(x, y, z, 50, 50) if scattered_grid_data?(x, y, z)
            z = z.flatten if z.is_a?(Array)
            GR.setfillcolorind(0)
            GR._surface_(x, y, z, GR::OPTION_FILLED_MESH)
          end

          def draw_surface(kvs)
            x, y, z = self.x, self.y, self.z
            x, y, z = GR.gridit(x, y, z, 200, 200) if scattered_grid_data?(x, y, z)
            z = z.flatten if z.is_a?(Array)
            if kvs[:accelerate] == false
              GR._surface_(x, y, z, GR::OPTION_COLORED_MESH)
            else
              require 'gr3'
              GR3.clear
              GR3.surface(x, y, z, GR::OPTION_COLORED_MESH)
            end
            Geometry::ColorData.new
          end

          def draw_triangular_surface(_options)
            GR.trisurface(x, y, z)
            Geometry::ColorData.new
          end

          def draw_triangular_contour(kvs)
            levels = kvs[:levels] || 20
            levels = linspace(*kvs[:zrange], [levels, 2].max) if levels.is_a?(Integer)
            levels = levels.to_a if levels.respond_to?(:to_a)
            unless levels.is_a?(Array) && !levels.empty? &&
                   levels.all? { |level| level.is_a?(Numeric) && level.real? && level.finite? }
              raise ArgumentError, 'expected a nonempty sequence of finite contour levels'
            end

            GR.tricontour(x, y, z, levels)
            Geometry::ColorData.new
          end

          def draw_shade(kvs)
            xform = kvs[:xform] || 5
            if [x, y].any? { |values| values.respond_to?(:isnan) ? values.isnan.any? : values.any? { |v| v.is_a?(Float) && v.nan? } }
              GR.shadelines(x, y, xform: xform)
            else
              GR.shadepoints(x, y, xform: xform)
            end
          end
        end
      end
    end
  end
end
