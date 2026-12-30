# frozen_string_literal: true

require_relative '../../test_helper'
require 'gr/plot/rendering'
require 'open3'
require 'rbconfig'
require 'tmpdir'

class PlotRenderingTest < Test::Unit::TestCase
  Rendering = GR::Plot::Rendering

  include GRCallAssertions

  def test_a_plot_composes_different_geometries_in_the_same_axes
    line = Rendering::Geometry.new(:line, [1, 2], [2, 3], nil, nil, 'r')
    scatter = Rendering::Geometry.new(:scatter, [2, 3], [3, 5], nil, nil, 'b')
    panel = Rendering::PlotObject.new(kind: :line, geometries: [line, scatter], options: { grid: false })
    figure = Rendering::Figure.new([panel])

    lines = capture_gr_calls(:polyline) do
      markers = capture_gr_calls(:polymarker) { figure.draw }
      assert_equal [[[2, 3], [3, 5], nil]], markers
    end

    assert_equal [[[1, 2], [2, 3]]], lines
    assert_equal [1, 3, 2, 5], panel.kvs[:window]
    assert_equal panel.viewport.inner, GR.inqviewport
  end

  def test_renderer_can_export_without_loading_the_public_plot_api
    script = <<~'RUBY_CODE'
      require 'gr/plot/rendering'

      abort 'loaded the facade' if GR.respond_to?(:plot) || GR.respond_to?(:savefig)
      rendering = GR::Plot::Rendering
      first = rendering::Geometry.new(:line, [1, 2], [1, 2])
      second = rendering::Geometry.new(:scatter, [1, 2], [2, 3])
      figure = rendering::Figure.new([
        rendering::PlotObject.new(kind: :line, geometries: [first],
                                  options: { clear: true, subplot: [0, 0.5, 0, 1], title: 'Left panel' }),
        rendering::PlotObject.new(kind: :scatter, geometries: [second],
                                  options: { update: true, subplot: [0.5, 1, 0, 1], title: 'Right panel' })
      ])
      figure.save(ARGV.fetch(0))
    RUBY_CODE

    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'figure.svg')
      lib = File.expand_path('../../../lib', __dir__)
      stdout, stderr, status = Open3.capture3(RbConfig.ruby, '-I', lib, '-e', script, filename)

      assert_predicate status, :success?, stdout + stderr
      svg = File.read(filename)
      assert_match(/Left panel/, svg)
      assert_match(/Right panel/, svg)
    end
  end

  def test_ruby_matrix_plots_export_without_loading_numo
    script = <<~'RUBY'
      require 'gr/plot'

      matrix = [[1, 2, 3], [4, 5, 6]]
      GR.plot([1, 2], [3, 4])
      GR.contour(matrix)
      GR.polarheatmap(matrix, xflip: true)
      GR.imshow(matrix, title: 'Ruby array')
      GR.savefig(ARGV.fetch(0))

      abort 'gr-plot loaded Numo' if defined?(Numo)
    RUBY

    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'array.svg')
      lib = File.expand_path('../../../lib', __dir__)
      stdout, stderr, status = Open3.capture3(RbConfig.ruby, '-I', lib, '-e', script, filename)

      assert_predicate status, :success?, stdout + stderr
      assert_match(/Ruby array/, File.read(filename))
    end
  end
end
