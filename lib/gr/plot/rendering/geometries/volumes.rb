# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Geometries
        module Volumes
          def draw_isosurface(kvs, v)
            vmin, vmax = v.is_a?(Array) ? v.flatten.minmax : v.minmax
            isovalue = kvs[:isovalue] || 0.5
            return if vmin == vmax || !isovalue.between?(vmin, vmax)

            viewport = kvs[:viewport]

            if viewport[3] - viewport[2] < viewport[1] - viewport[0]
              width = viewport[3] - viewport[2]
              centerx = 0.5 * (viewport[0] + viewport[1])
              xmin = [centerx - 0.5 * width, viewport[0]].max
              xmax = [centerx + 0.5 * width, viewport[1]].min
              ymin = viewport[2]
              ymax = viewport[3]
            else
              height = viewport[1] - viewport[0]
              centery = 0.5 * (viewport[2] + viewport[3])
              xmin = viewport[0]
              xmax = viewport[1]
              ymin = [centery - 0.5 * height, viewport[2]].max
              ymax = [centery + 0.5 * height, viewport[3]].min
            end

            nx, ny, nz = Grid.volume_shape(v)
            max_uint = (2**16 - 1)
            level = ((isovalue - vmin).fdiv(vmax - vmin) * max_uint).round
            rotation = ((kvs[:rotation] || 40) * Math::PI / 180.0)
            tilt = ((kvs[:tilt] || 60) * Math::PI / 180.0)
            r = 2.5
            require 'gr3'
            if defined?(Numo::DFloat)
              data = Numo::DFloat.cast(v)
              values = Numo::UInt16.cast(((data - vmin) / (vmax - vmin) * max_uint).round)
            else
              values = v.map do |plane|
                plane.map do |row|
                  row.map { |value| ((value - vmin).fdiv(vmax - vmin) * max_uint).round }
                end
              end
            end
            GR3.clear
            mesh = GR3.createisosurfacemesh(values, [2.0 / (nx - 1), 2.0 / (ny - 1), 2.0 / (nz - 1)],
                                            [-1, -1, -1],
                                            level)
            GR.selntran(0)
            begin
              color = kvs[:color] || [0.0, 0.5, 0.8]
              color = Style.rgb(color) if color.is_a?(Integer)
              GR3.setbackgroundcolor(1, 1, 1, 0)
              GR3.drawmesh(mesh, 1, [0, 0, 0], [0, 0, 1], [0, 1, 0], color, [1, 1, 1])
              GR3.cameralookat(r * Math.sin(tilt) * Math.sin(rotation),
                               r * Math.cos(tilt), r * Math.sin(tilt) * Math.cos(rotation),
                               0, 0, 0, 0, 1, 0)
              GR3.drawimage(xmin, xmax, ymin, ymax, 500, 500, GR3::DRAWABLE_GKS)
            ensure
              GR3.deletemesh(mesh)
              GR.selntran(1)
            end
          end

          private

          def draw_volume(kvs)
            algorithm = kvs[:algorithm] || 0
            w, h, ratio = GR.inqvpsize
            GR.setpicturesizeforvolume((w * ratio).round, (h * ratio).round)
            require 'gr3'
            GR3.clear
            lighting = GR3.getlightparameters
            GR3.setlightparameters(0.8, 0.2, 0.1, 10.0)
            begin
              range = GR3.volume(c, algorithm)
            ensure
              GR3.setlightparameters(*lighting)
            end
            Geometry::ColorData.new(range: range, range_key: :crange)
          end

          def draw_isosurface_geometry(kvs)
            draw_isosurface(kvs, z)
          end
        end
      end
    end
  end
end
