# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Grid
        module_function

        def matrix_shape(data)
          if GRCommons::GRCommonUtils.narray?(data)
            return data.shape if data.ndim == 2 && !data.empty?

            return
          end

          return unless data.is_a?(Array) && data.first.is_a?(Array) && !data.first.empty?

          width = data.first.length
          if data.all? { |row| row.is_a?(Array) && row.length == width && row.none?(Array) }
            [data.length, width]
          end
        end

        def volume_shape(data)
          if GRCommons::GRCommonUtils.narray?(data)
            return data.shape if data.ndim == 3 && !data.empty?

            return
          end

          return unless data.is_a?(Array) && data.first.is_a?(Array)

          plane_shape = matrix_shape(data.first)
          if plane_shape && data.all? { |plane| plane.is_a?(Array) && matrix_shape(plane) == plane_shape }
            [data.length, *plane_shape]
          end
        end

        def finite_volume?(data)
          if GRCommons::GRCommonUtils.narray?(data)
            data.isfinite.all?
          else
            data.all? do |plane|
              plane.all? do |row|
                row.all? { |value| value.is_a?(Numeric) && value.real? && value.finite? }
              end
            end
          end
        end
      end
    end
  end
end
