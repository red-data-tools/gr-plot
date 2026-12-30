# frozen_string_literal: true

require_relative '../test_helper'
require 'gr/plot'
require 'tmpdir'
require 'zlib'

class PlotTest < Test::Unit::TestCase
  include GRCallAssertions

  def setup
    @plot = GR::Plot.new
  end

  def test_minmax
    assert_equal [Float::INFINITY, -Float::INFINITY], @plot.send(:minmax, :line)
  end

  def test_plot_args_uses_indices_for_single_series
    plot = GR::Plot.new([10, 20, 30])

    assert_equal [[[1.0, 2.0, 3.0], [10, 20, 30], nil, nil, nil]], plot.args
  end

  def test_plot_args_keeps_x_y_series
    plot = GR::Plot.new([1, 2, 3], [10, 20, 30])

    assert_equal [[[1, 2, 3], [10, 20, 30], nil, nil, nil]], plot.args
  end

  def test_plot_args_applies_callable_y_values
    plot = GR::Plot.new([1, 2, 3], ->(x) { x * x })

    assert_equal [[[1, 2, 3], [1, 4, 9], nil, nil, nil]], plot.args
  end

  def test_plot_args_does_not_mutate_series_arguments
    series = [[1, 2, 3], [10, 20, 30], { spec: 'r' }]

    GR::Plot.new(series)

    assert_equal [[1, 2, 3], [10, 20, 30], { spec: 'r' }], series
  end

  def test_log_plot_skips_missing_and_nonpositive_data_when_finding_limits
    plot = GR.plot([nil, -1, 0, 1, 2, Float::INFINITY], ylog: true)
    assert_equal [1, 2], plot.kvs[:yrange]
    assert_equal [1.0, 10.0], GR.plot([-2, -1], ylog: true).kvs[:yrange]
    assert_raise(ArgumentError) { GR.plot([1, 2], ylog: true, ylim: [0, 2]) }
  end

  def test_empty_data_uses_a_finite_window
    [[[], [0.0, 1.0]], [[Float::NAN, Float::INFINITY], [0.0, 1.0]]].each do |data, range|
      assert_equal range, GR.plot(data).kvs[:window][2..3]
    end
  end

  def test_plot_expands_constant_negative_data
    plot = GR.plot([-2, -2])

    assert_equal [-2.2, -1.8], plot.kvs[:yrange]
    assert_operator plot.kvs[:window][2], :<, plot.kvs[:window][3]
  end

  def test_grid_plots_accept_a_rectangular_ruby_matrix
    matrix = [[1, 2, 3], [3, 4, 5], [6, 7, 8], [9, 10, 11]]

    [:contour, :contourf, :wireframe, :surface].each do |kind|
      plot = GR.public_send(kind, matrix, accelerate: false)
      x, y, z = plot.args.first
      assert_equal [1, 2, 3], x
      assert_equal [1, 2, 3, 4], y
      assert_equal matrix, z.to_a
    end
  end

  def test_contour_keeps_explicit_grid_coordinates
    x = [10, 20, 30]
    y = [40, 60]
    z = Numo::DFloat[[1, 2, 3], [4, 5, 6]]

    plot = GR.contour(x, y, z)

    assert_equal [x, y, z], plot.args.first.first(3)
    assert_equal [10, 30], plot.kvs[:xrange]
    assert_equal [40, 60], plot.kvs[:yrange]
  end

  def test_contour_accepts_flat_grid_values
    assert_nothing_raised do
      GR.contour([1, 2, 3], [10, 20], [1, 2, 3, 4, 5, 6])
    end
  end

  def test_tricont_uses_requested_levels
    coordinates = [[0, 1, 0], [0, 0, 1], [0, 2, 4]]
    calls = capture_gr_calls(:tricontour) { GR.tricont(*coordinates, levels: [0.5, 2, 3.5]) }
    assert_equal [[*coordinates, [0.5, 2, 3.5]]], calls

    calls = capture_gr_calls(:tricontour) { GR.tricont(*coordinates, levels: 3) }
    assert_equal [[*coordinates, [0, 2, 4]]], calls
    [[], '0.5', [Float::NAN]].each do |levels|
      assert_raise(ArgumentError) { GR.tricont(*coordinates, levels: levels) }
    end
  end

  def test_triangular_plots_expand_grid_coordinates
    [:tricont, :trisurf].each do |kind|
      x, y, z = GR.public_send(kind, [[1, 2, 3], [4, 5, 6]]).args.first
      assert_equal [1, 2, 3, 1, 2, 3], x
      assert_equal [1, 1, 1, 2, 2, 2], y
      assert_equal [1, 2, 3, 4, 5, 6], z.to_a
    end
  end

  def test_imshow_loads_png_files
    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'pixel.png')
      png = "\x89PNG\r\n\x1a\n".b
      chunks = {
        'IHDR' => [1, 1, 8, 2, 0, 0, 0].pack('NNC5'),
        'IDAT' => Zlib.deflate([0, 255, 0, 0].pack('C*')),
        'IEND' => ''.b
      }
      chunks.each do |type, data|
        png << [data.bytesize].pack('N') << type << data << [Zlib.crc32(type + data)].pack('N')
      end
      File.binwrite(filename, png)

      plot = GR.imshow(filename)
      assert_equal filename, plot.args.first[2]
      assert_raise(ArgumentError) { GR.imshow(File.join(dir, 'missing.png')) }
    end
  end

  def test_imshow_accepts_constant_and_clipped_matrix_values
    assert_nothing_raised { GR.imshow([[5, 5], [5, 5]]) }
    assert_nothing_raised { GR.imshow([[0, 1], [2, 3]], clim: [1, 2]) }
    assert_raise(ArgumentError) { GR.imshow([1, 2, 3]) }
  end

  def test_rectangular_heatmap_uses_explicit_cell_coordinates
    plot = nil
    calls = capture_gr_calls(:drawimage) do
      plot = GR.heatmap([2, 4, 6], [10, 20], [[1, 2, 3], [4, 5, 6]])
    end

    assert_equal [1.0, 7.0, 5.0, 25.0, 3, 2], calls.fetch(0).first(6)
    assert_equal [1.0, 7.0, 5.0, 25.0], plot.kvs[:window]
  end

  def test_nonuniform_heatmap_accepts_centers_and_edges
    matrix = [[1, 2, 3], [4, 5, 6]]

    assert_nothing_raised { GR.nonuniformheatmap(matrix) }
    plot = GR.nonuniformheatmap([1, 2, 4, 8], [10, 20, 40], matrix)
    assert_equal [1, 8, 10, 40], plot.kvs[:window]
    assert_raise(ArgumentError) { GR.heatmap([1, 2], [10, 20], matrix) }
    assert_raise(ArgumentError) { GR.heatmap([[1, 2], [3]]) }
  end

  def test_polar_heatmap_keeps_color_order_when_flipped
    calls = capture_gr_calls(:polarcellarray) do
      GR.polarheatmap([[1, 2, 3], [4, 5, 6]], xflip: true, yflip: true)
    end
    assert_equal [0, 0, 0.0, 360.0, 0.0, 1.0, 3, 2, [1255, 1204, 1153, 1102, 1051, 1000]], calls.fetch(0)
  end

  def test_nonuniform_polar_heatmap_uses_edges_in_radians_and_world_radii
    calls = capture_gr_calls(:nonuniformpolarcellarray) do
      GR.nonuniformpolarheatmap([0, Math::PI / 2, Math::PI], [1, 2, 4], [[1, 2], [3, 4]],
                               theta_zero_location: 'N', theta_direction: -1)
    end
    assert_equal [[90.0, 0.0, -90.0], [0.25, 0.5, 1.0], 2, 2, [1000, 1085, 1170, 1255]], calls.fetch(0)
    assert_nothing_raised { GR.nonuniformpolarheatmap([[1, 2, 3], [4, 5, 6]]) }
  end

  def test_heatmaps_and_matrix_images_allow_missing_colors
    matrix = [[Float::NAN, 2], [nil, 4]]
    [:heatmap, :imshow].each do |kind|
      calls = capture_gr_calls(:drawimage) { GR.public_send(kind, matrix) }
      colors = calls.fetch(0).last
      assert_equal [0, 0], [colors[0], colors[2]]
      assert colors[1].positive?
    end
    calls = capture_gr_calls(:nonuniformcellarray) { GR.nonuniformheatmap(matrix) }
    assert_equal [-1, 1000, -1, 1255], calls.fetch(0).last
    assert_nothing_raised { GR.polarheatmap([[Float::NAN]]) }
  end

  def test_colorbar_respects_the_heatmap_color_limits
    calls = capture_gr_calls(:cellarray) do
      GR.heatmap([[0, 10], [20, 30]], clim: [5, 15], levels: [5, 10, 15])
    end
    assert_equal [0, 1, 5, 15, 1, 3, [1255, 1128, 1000]], calls.fetch(0)
  end

  def test_log_heatmap_maps_powers_of_ten_to_evenly_spaced_colors
    calls = capture_gr_calls(:nonuniformcellarray) do
      GR.nonuniformheatmap([[0, 1, 10, 100]], zlog: true)
    end
    assert_equal [-1, 1000, 1128, 1255], calls.fetch(0).last
  end

  def test_horizontal_barplot_preserves_caller_options
    options = { horizontal: true, baseline: 2 }.freeze
    plot = GR.barplot(%w[a b], [3, 5], options)

    assert_equal %w[a b], plot.kvs[:yticklabels]
    assert_equal [2, 3, 2, 5], plot.args.first[0]
    assert_raise(ArgumentError) { GR.barplot(['a'], [3, 5]) }
  end

  def test_shade_uses_lines_for_nan_breaks_in_either_axis
    broken = [1, Float::NAN, 3]
    values = [1, 2, 3]
    [[broken, values], [values, broken], [values, Numo::DFloat.cast(broken)]].each do |x, y|
      calls = capture_gr_calls(:shadelines) { GR.shade(x, y) }
      assert_equal 1, calls.length
    end
  end

  def test_ax_suppresses_the_post_render_axes_on_3d_plots
    data = [[1, 2], [2, 3], [3, 4]]

    visible = capture_gr_calls(:axes3d) { GR.plot3(*data) }
    hidden = capture_gr_calls(:axes3d) { GR.plot3(*data, ax: true) }

    assert_not_empty visible
    assert_empty hidden
  end

  def test_3d_axes_are_drawn_once_with_or_without_a_grid
    series = [[1, 2], [2, 3], [3, 4]]
    [true, false].each do |grid|
      [false, true].each do |multiple|
        data = multiple ? [series, series.reverse] : series
        calls = capture_gr_calls(:axes3d) { GR.plot3(*data, grid: grid) }

        assert_equal 2, calls.length, "grid: #{grid}, multiple series: #{multiple}"
      end
    end

    calls = capture_gr_calls(:axes3d) { GR.plot3([], [], [], grid: false) }
    assert_equal 2, calls.length
  end

  def test_3d_title_is_drawn_once
    calls = capture_gr_calls(:text) do
      GR.plot3([1, 2], [2, 3], [3, 4], title: '3D title')
    end

    assert_equal ['3D title'], calls.map(&:last)
  end

  def test_ax_suppresses_polar_labels_and_heatmap_grid
    labels = capture_gr_calls(:text) { GR.polar([0, Math::PI], [1, 2], ax: true) }
    rings = capture_gr_calls(:drawarc) { GR.polarheatmap([[1, 2], [3, 4]], ax: true) }

    assert_empty labels
    assert_empty rings
  end

  def test_panzoom_preserves_3d_and_color_ranges
    x = [1, 2, 3]
    y = [2, 3, 4]
    z = [3, 5, 7]
    GR.plot3(x, y, z)

    plot = GR.plot3(x, y, z, panzoom: [0, 0, 0.5])

    assert_equal [3, 7], plot.kvs[:zrange]
    assert_equal [3, 7], plot.kvs[:crange]
    window = plot.kvs[:window].map { |value| value.round(6) }
    assert_equal [1.5, 2.5, 2.5, 3.5], window
  end

  def test_background_is_limited_to_its_subplot_on_a_rectangular_workstation
    [[800, 400], [400, 800]].each do |size|
      plot = nil
      calls = capture_gr_calls(:fillrect) do
        plot = GR.plot([1, 2], GR.subplot(2, 2, 2, size: size, backgroundcolor: 4))
      end

      assert_equal [plot.kvs[:vp]], calls
    end
  end

  def test_step_stairs_and_polar_reject_mismatched_coordinate_counts_before_drawing
    [:step, :stairs, :polar].each do |kind|
      calls = capture_gr_calls(:clearws) do
        assert_raise(ArgumentError) { GR.public_send(kind, [1, 2, 3], [4]) }
        assert_raise(ArgumentError) { GR.public_send(kind, [], [4]) }
        assert_raise(ArgumentError) { GR.public_send(kind, Numo::DFloat[1], Numo::DFloat[2, 3]) }
      end

      assert_empty calls
      assert_nothing_raised { GR.public_send(kind, [], []) }
    end
  end

  def test_stairs_legend_uses_the_plot_line_spec_and_only_labeled_series
    calls = capture_gr_calls(:polymarker) do
      GR.stairs([[1, 2], [3, 4]], [[1, 2], [4, 5]], spec: 'o', labels: ['First'])
    end

    assert_equal 3, calls.length
  end

  def test_scatter_legend_draws_a_marker_without_a_line
    line_calls = capture_gr_calls(:polyline) do
      GR.scatter([1, 2], labels: 'Points')
    end
    marker_calls = capture_gr_calls(:polymarker) do
      GR.scatter([1, 2], labels: 'Points')
    end

    assert_empty line_calls
    assert_equal 2, marker_calls.length
    assert_nothing_raised { GR.plot([1, 2], labels: nil) }
  end

  def test_scatter_colors_respect_shared_limits_and_skip_missing_values
    [:scatter, :scatter3].each do |kind|
      calls = capture_gr_calls(:setmarkercolorind) do
        GR.public_send(kind, [1, 2, 3], [2, 3, 4], [3, 4, 5], [5, nil, 10], clim: 0..20)
      end

      assert_equal [[1064], [1128]], calls
    end
  end

  def test_colored_lines_accept_numo_arrays
    x = Numo::DFloat[1, 2]
    y = Numo::DFloat[3, 4]
    colors = Numo::UInt8[5, 10]
    calls = capture_gr_calls(:gdp) do
      GR.plot(x, y, nil, colors, clim: 5..10, linewidth: 2)
    end

    assert_equal [[x, y, GR::GDP_DRAW_LINES, [200, GR.inqcolor(1000), 200, GR.inqcolor(1255)]]], calls
  end

  def test_scatter_accepts_integer_numo_color_values
    calls = capture_gr_calls(:setmarkercolorind) do
      GR.scatter([1, 2], [2, 3], nil, Numo::UInt8[5, 10], clim: 5..10)
    end

    assert_equal [[1000], [1255]], calls
  end

  def test_polar_paths_keep_fractional_coordinates_for_integer_numo_radii
    plot = GR::Plot.new(window: [0, 2 * Math::PI, 0, 4])
    calls = capture_gr_calls(:polyline) do
      plot.plot_polar([0, 0, 0], Numo::UInt8[1, 2, 3])
    end

    assert_equal [[[0.25, 0.5, 0.75], [0, 0, 0]]], calls
  end

  def test_isosurface_draws_its_title
    calls = capture_gr_calls(:text) do
      GR.isosurface(Numo::DFloat.zeros(2, 2, 2), title: 'Isosurface')
    end

    assert_equal ['Isosurface'], calls.map(&:last)
  end

  def test_marker_only_spec_is_honored_for_colored_lines_and_polar_lines
    calls = capture_gr_calls(:gdp) do
      GR.plot([1, 2], [3, 4], nil, [5, 6], spec: 'o')
    end
    assert_empty calls
    calls = capture_gr_calls(:polymarker) { GR.polar([0, Math::PI], [1, 2], spec: 'o') }
    assert_equal 1, calls.length
  end

  def test_hold_derives_color_limits_when_the_base_plot_has_no_colors
    base = GR.plot([1, 2], [3, 4])
    overlay = nil
    calls = capture_gr_calls(:setmarkercolorind) do
      overlay = GR.scatter([1, 2], [3, 4], nil, [10, 20], GR.hold)
    end

    assert_equal base.kvs[:window], overlay.kvs[:window]
    assert_equal [10, 20], overlay.kvs[:crange]
    assert_equal [[1000], [1255]], calls
  end

  def test_hold_keeps_a_usable_color_range_and_honors_overrides
    GR.scatter([1, 2], [3, 4], nil, [0, 100])
    options = GR.hold

    calls = capture_gr_calls(:setmarkercolorind) do
      GR.scatter([1, 2], [3, 4], nil, [25, 50], options)
    end
    assert_equal [[1064], [1128]], calls

    calls = capture_gr_calls(:setmarkercolorind) do
      GR.scatter([1, 2], [3, 4], nil, [25, 50], options.merge(clim: [25, 50]))
    end
    assert_equal [[1000], [1255]], calls
  end

  def test_hold_restores_the_previous_subplot_viewport_and_window
    base = GR.plot([1, 2], [3, 4], GR.subplot(1, 2, 2, xlog: true))
    options = GR.hold
    GR.plot([10, 20], [10, 20])

    overlay = GR.plot([1, 2], [3, 4], options)

    assert_equal base.kvs[:subplot], overlay.kvs[:subplot]
    assert_equal base.kvs[:viewport], GR.inqviewport
    assert_equal base.kvs[:window], GR.inqwindow
    assert_equal GR::OPTION_X_LOG, GR.inqscale
  end

  def test_savefig_replays_every_subplot_with_temporary_options
    first = GR.plot([1, 2], GR.subplot(1, 2, 1, title: 'First panel'))
    second = GR.plot([3, 4], GR.subplot(1, 2, 2, title: 'Second panel'))
    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'panels.svg')
      GR.savefig(filename, title: 'Export panel')

      svg = File.read(filename)
      assert_match(/First panel/, svg)
      assert_match(/Export panel/, svg)
      assert_equal 'Second panel', second.kvs[:title]
      assert_equal [first, second], GR::Plot.figure_plots
    end
  end

  def test_savefig_keeps_held_series_on_one_svg_page
    GR.plot([1, 2], [1, 2], grid: false, xlim: [1, 2], ylim: [1, 2])
    GR.plot([1, 2], [2, 1], GR.hold)

    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'overlay.svg')
      GR.savefig(filename)

      assert_equal ['overlay.svg'], Dir.children(dir)
      lines = File.read(filename).scan(/<polyline[^>]*points="([^"]+)"/).flatten
      diagonal_slopes = lines.filter_map do |points|
        endpoints = points.split
        next unless endpoints.length == 2

        (x1, y1), (x2, y2) = endpoints.map { |point| point.split(',').map(&:to_f) }
        (x2 - x1) * (y2 - y1) <=> 0
      end
      assert_include diagonal_slopes, -1
      assert_include diagonal_slopes, 1
    end
  end

  def test_savefig_rejects_unsupported_extensions_before_opening_a_workstation
    GR.plot([1, 2])

    Dir.mktmpdir do |dir|
      calls = capture_gr_calls(:beginprint) do
        %w[figure.unsupported .unsupported].each do |name|
          error = assert_raise(ArgumentError) { GR.savefig(File.join(dir, name)) }
          assert_match(/unsupported figure format: \.unsupported/, error.message)
        end
      end
      assert_empty calls
      assert_empty Dir.children(dir)
    end
  end

  def test_savefig_accepts_uppercase_and_extensionless_filenames
    GR.plot([1, 2])

    Dir.mktmpdir do |dir|
      GR.savefig(File.join(dir, 'uppercase.SVG'))
      GR.savefig(File.join(dir, 'postscript'))

      assert_match(/<svg/, File.read(File.join(dir, 'uppercase.svg')))
      assert_match(/\A%!PS/, File.read(File.join(dir, 'postscript')))
    end
  end

  def test_savefig_closes_the_print_workstation_after_an_error
    GR.plot([1, 2])
    Dir.mktmpdir do |dir|
      filename = File.join(dir, 'failed.svg')
      assert_raise(ArgumentError) { GR.savefig(filename, xlim: [2, 1]) }

      filename = File.join(dir, 'retry.svg')
      GR.savefig(filename)
      assert_predicate File.size(filename), :positive?
    end
  end

  def test_isosurface_handles_constant_and_out_of_range_values
    assert_nothing_raised { GR.isosurface(Numo::DFloat.ones(2, 2, 2)) }
    grid = Numo::DFloat.new(2, 2, 2).seq
    assert_nothing_raised { GR.isosurface(grid, isovalue: -1) }
    assert_nothing_raised { GR.isosurface(grid, isovalue: 3.5, color: 0xff0000) }
    assert_raise(ArgumentError) { GR.isosurface(Numo::DFloat.ones(2, 2, 1)) }
    assert_raise(ArgumentError) { GR.isosurface(grid, isovalue: Float::NAN) }
  end

  def test_volume_uses_spatial_z_limits_and_validates_its_voxels
    voxels = Numo::DFloat.new(4, 4, 4).seq / 63
    plot = GR.volume(voxels)

    assert_equal [-1, 1], plot.kvs[:zrange]
    assert_equal [-1.0, 1.0], plot.kvs[:zaxis][1]
    assert_raise(ArgumentError) { GR.volume([[1, 2], [3, 4]]) }
    assert_raise(ArgumentError) { GR.volume(voxels, algorithm: 3) }
  end

  def test_stem_window_contains_the_baseline
    plot = nil
    calls = capture_gr_calls(:polyline) { plot = GR.stem([3, 5], baseline: 2) }

    assert_equal [2, 5], plot.kvs[:yrange]
    assert_equal [[2, 3], [2, 5], [2, 2]], calls.map(&:last)
    assert_equal [1, 5], GR.stem([3, 5], ylog: true).kvs[:yrange]
  end

  def test_subplot_accepts_ranges_and_unordered_indices
    assert_equal({ subplot: [0.0, 1.0, 0.5, 1.0], clear: true, update: false }, GR.subplot(2, 2, 1..2))
    assert_equal({ subplot: [0.0, 1.0, 0.0, 1.0], clear: true, update: true }, GR.subplot(2, 2, [4, 1]))
    assert_raise(ArgumentError) { GR.subplot(2, 2, [0, 5]) }
    assert_raise(ArgumentError) { GR.subplot(2, 0, 1) }
    assert_raise(ArgumentError) { GR.subplot(2, 2, []) }
  end

  def test_grouped_ranges_and_integer_narrays_keep_callable_y_values
    plot = GR.plot([1..3, ->(x) { x / 2.0 }], [Numo::Int32[2, 4], ->(x) { x / 3.0 }])

    assert_equal [1, 2, 3], plot.args.first[0]
    assert_equal [0.5, 1.0, 1.5], plot.args.first[1]
    assert_equal [2.0 / 3, 4.0 / 3], plot.args.last[1]
  end

  def test_contour_accepts_a_callable_on_a_grid
    plot = GR.contour([1, 2, 3], [2, 4], ->(x, y) { x + y })

    assert_equal [[3.0, 4.0, 5.0], [5.0, 6.0, 7.0]], plot.args.first[2].to_a
  end

  def test_series_restores_transparency_after_drawing_raises
    previous = GR.inqtransparency
    GR.settransparency(0.75)

    assert_raise(ArgumentError) { GR.plot([1, 2], [3], alpha: 0.25) }
    assert_in_delta 0.75, GR.inqtransparency, 1e-5
  ensure
    GR.settransparency(previous)
  end

  def test_polar_grid_can_be_disabled_without_hiding_the_outer_circle
    calls = capture_gr_calls(:drawarc) do
      GR.polar([0, Math::PI], [1, 2], grid: false)
    end

    assert_equal [[-1, 1, -1, 1, 0, 360]], calls
  end

  def test_polar_grid_positions_ticks_relative_to_the_radial_limit
    calls = capture_gr_calls(:drawarc) do
      GR.polar([0, Math::PI], [1, 2], ylim: [0.3, 1.3])
    end

    inner_radii = calls[0...-1].map { |args| args[1] }
    assert_in_delta 0.1, inner_radii.first
    assert_in_delta 0.9, inner_radii.last
  end

  def test_heatmap_draws_a_colorbar
    assert_nothing_raised { GR.heatmap([[1, 2], [3, 4]]) }
  end

  def test_log_heatmap_draws_a_colorbar
    assert_nothing_raised { GR.heatmap([[1, 2], [3, 4]], zlog: true) }
  end

  def test_version_is_loaded_by_plot_require
    assert_match(/\A\d+\.\d+\.\d+\z/, GR::Plot::VERSION)
  end
end
