# frozen_string_literal: true

require_relative '../../test_helper'
require 'gr/plot'

class PlotHistogramTest < Test::Unit::TestCase
  include GRCallAssertions

  def test_horizontal_histogram_swaps_axes_and_bar_coordinates
    plot = nil
    calls = capture_gr_calls(:fillrect) do
      plot = GR.histogram([2, 3, 4, 6], nbins: 2, horizontal: true)
    end

    assert_equal [0.0, 3.0, 2.0, 6.0], plot.kvs[:window]
    assert_equal [[0.0, 3, 2.0, 4.0], [0.0, 1, 4.0, 6.0]], calls.each_slice(2).map(&:first)
  end

  def test_horizontal_histogram_uses_a_positive_baseline_on_a_log_axis
    calls = capture_gr_calls(:fillrect) do
      GR.histogram([2, 3, 4, 6], nbins: 2, horizontal: true, xlog: true)
    end

    assert_equal [1, 3, 2.0, 4.0], calls.first
  end

  def test_logarithmic_histogram_spaces_bin_edges_geometrically
    assert_equal [[1.0, 10.0, 100.0], [2, 1]],
                 GR.histogram([1, 10, 100], nbins: 2, xlog: true).args.first.first(2)
    assert_equal [[2, 1], [1.0, 10.0, 100.0]],
                 GR.histogram([1, 10, 100], nbins: 2, horizontal: true, ylog: true).args.first.first(2)
  end

  def test_logarithmic_histogram_uses_the_held_sample_axis_scale
    GR.plot([1, 100], [1, 3], xlog: true)

    histogram = GR.histogram([1, 10, 100], GR.hold.merge(nbins: 2))
    assert_equal [1.0, 10.0, 100.0], histogram.args.first.first
  end

  def test_logarithmic_histogram_rejects_nonpositive_sample_values
    assert_raise(ArgumentError) { GR.histogram([0, 10], xlog: true) }
    assert_raise(ArgumentError) { GR.histogram([-10, -1], horizontal: true, ylog: true) }
  end

  def test_logarithmic_count_axis_skips_bins_with_zero_count
    calls = capture_gr_calls(:fillrect) do
      GR.histogram([1, 100], nbins: 4, xlog: true, ylog: true)
    end

    assert_equal 4, calls.length
    assert(calls.all? { |coordinates| coordinates[2..3].all?(&:positive?) })
  end

  def test_polar_histogram_draws_every_bin_with_the_requested_angle_direction
    plot = nil
    calls = capture_gr_calls(:fillarc) do
      plot = GR.polarhistogram([0, 0, Math::PI / 2, Math::PI], nbins: 2, ylim: [0, 3],
                                theta_zero_location: 'N', theta_direction: -1)
    end

    assert_kind_of GR::Plot, plot
    assert_equal [[-1.0, 1.0, -1.0, 1.0, 90.0, 0.0],
                  [-1.0 / 3, 1.0 / 3, -1.0 / 3, 1.0 / 3, 0.0, -90.0]], calls.each_slice(2).map(&:first)
  end

  def test_hist_matches_julia_binning
    edges, counts = GR.send(:hist, [1, 2, 2, 3, 3, 3], 3)

    assert_equal [1.0, 1.6666666666666665, 2.333333333333333, 3.0], edges
    assert_equal [1, 2, 3], counts
  end

  def test_hist_assigns_exact_edges_to_the_lower_bin
    assert_equal [[0.1, 0.55, 1.0], [2, 1]], GR.send(:hist, [0.1, 0.55, 1], 2)
  end

  def test_hist_honors_one_explicit_bin
    assert_equal [[1.0, 5.0], [3]], GR.send(:hist, [1, 2, 5], 1)
  end

  def test_hist_accepts_extreme_finite_values
    edges, counts = GR.send(:hist, [-Float::MAX, 0, Float::MAX], 2)

    assert_equal [-Float::MAX, 0.0, Float::MAX], edges
    assert_equal [2, 1], counts
  end

  def test_hist_rejects_nonfinite_data_and_fractional_bin_counts
    assert_raise(ArgumentError) { GR.send(:hist, [1, Float::NAN], 2) }
    assert_raise(ArgumentError) { GR.send(:hist, [1, 2], 2.5) }
  end

  def test_hist_rejects_empty_data
    assert_raise(ArgumentError) do
      GR.send(:hist, [], 3)
    end
  end
end
