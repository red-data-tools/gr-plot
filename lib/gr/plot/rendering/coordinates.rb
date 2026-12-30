# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      module Coordinates
        private

        # https://gist.github.com/rysk-t/8d1aef0fb67abde1d259#gistcomment-1925021
        def linspace(low, high, num)
          return [low] if num == 1

          [*0..(num - 1)].collect { |i| low + i.to_f * (high - low) / (num - 1) }
        end
      end
    end
  end
end
