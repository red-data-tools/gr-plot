# frozen_string_literal: true

require 'gr'
require 'forwardable'
require_relative 'plot/version'
autoload :GR3, 'gr3'

require_relative 'plot/histogram'
require_relative 'plot/rendering'

module GR
  # This class offers a simple, matlab-style API built on top of the GR package.
  # The class name Plot may be changed in the future.
  class Plot
    include Rendering::Coordinates

    # Plot kinds conform to GR.jl
    PLOT_KIND = Rendering::PLOT_KINDS

    # Keyword options conform to GR.jl.
    KW_ARGS = %i[
      accelerate
      algorithm
      alpha
      ax
      backgroundcolor
      barwidth
      baseline
      borderwidth
      clabels
      clines
      clear
      clim
      color
      colormap
      crange
      dpi
      figsize
      font
      grid
      horizontal
      isovalue
      keepaspect
      kind
      label
      labels
      levels
      linewidth
      location
      markersize
      nbins
      panzoom
      ratio
      rotation
      scale
      size
      spec
      subplot
      theta_direction
      theta_zero_location
      tilt
      title
      update
      viewport
      vp
      where
      window
      xaxis
      xflip
      xform
      xlabel
      xlim
      xlog
      xrange
      xticklabels
      xticks
      yaxis
      yflip
      ylabel
      ylim
      ylog
      yrange
      yticklabels
      yticks
      zaxis
      zflip
      zlabel
      zlim
      zlog
      zrange
      zticks
    ].freeze

    FONTS = Rendering::Style::FONTS
    THETA_ZERO_LOCATION = Rendering::Coordinates::THETA_ZERO_LOCATION
    COLORS = Rendering::Style::COLORS
    DISTINCT_CMAP = Rendering::Style::DISTINCT_CMAP

    @last_plot = nil
    @scheme = 0

    class << self
      attr_accessor :last_plot, :scheme

      def figure_plots
        @figure_plots ||= []
      end

      def usecolorscheme(index)
        raise 'Invalid color scheme' unless index >= 1 && index <= 4

        @scheme = index
      end
    end

    attr_accessor :args, :kvs, :scheme

    def initialize(*raw_args)
      # Keywords are cloned to avoid disruptive changes
      @kvs = raw_args.last.is_a?(Hash) ? raw_args.pop.dup : {}
      @args = plot_args(raw_args) # method name is the same as Julia/Python

      # Check keyword options.
      kvs.each_key { |k| warn "Unknown keyword: #{k}" unless KW_ARGS.include? k }

      # label(singular form) is a original keyword arg which GR.jl does not have.
      kvs[:labels] ||= [kvs[:label]] if kvs.has_key? :label
      kvs[:labels] = Array(kvs[:labels]) if kvs[:labels]

      # Don't use ||= here, because we need to tell `false` from `nil`
      kvs[:size]    = [600, 450]   unless kvs.has_key? :size
      kvs[:ax]      = false        unless kvs.has_key? :ax
      kvs[:subplot] = [0, 1, 0, 1] unless kvs.has_key? :subplot
      kvs[:clear]   = true         unless kvs.has_key? :clear
      kvs[:update]  = true         unless kvs.has_key? :update

      @scheme = self.class.scheme
    end

    def plot_data(figure = true)
      Rendering::Figure.new([rendering_plot]).draw
      return unless figure

      self.class.figure_plots.clear if kvs[:clear]
      self.class.figure_plots << self
      self.class.last_plot = self
    end

    def to_svg
      GR.show(false) if ENV['GKS_WSTYPE'] == 'svg'
    end

    extend Forwardable
    def_delegators :rendering_plot, :set_viewport, :set_window, :apply_window, :draw_axes, :draw_polar_axes,
                   :colorbar, :draw_legend

    def plot_polar(theta, radius, mask = 0)
      Rendering::Geometry.new(:polar).draw_polar_path(kvs, theta, radius, mask)
    end

    def plot_img(image)
      Rendering::Geometry.new(:imshow).draw_image(kvs, image)
    end

    def plot_iso(volume)
      Rendering::Geometry.new(:isosurface).draw_isosurface(kvs, volume)
    end

    def rgb(color)
      Rendering::Style.rgb(color)
    end

    private

    def rendering_plot(options = kvs)
      kind = options[:kind] || :line
      geometries = args.map do |x, y, z, c, spec|
        Rendering::Geometry.new(kind, x, y, z, c, spec)
      end
      Rendering::PlotObject.new(kind: kind, geometries: geometries, options: options, scheme: scheme)
    end

    def minmax(kind)
      rendering_plot.axes.compute_ranges(kind)
    end

    def plot_args(args)
      args = [args] unless args.all? do |series|
        series.is_a?(Array) && (narray?(series.first) || (!series.first.nil? && series.first.respond_to?(:to_a)))
      end
      args.map do |xyzc|
        xyzc = xyzc.dup
        spec = nil
        case xyzc.last
        when String
          spec = xyzc.pop
        when Hash
          spec = xyzc.pop[:spec]
        end

        x, y, z, c = xyzc.map { |i| plot_arg(i) }
        if xyzc.size == 1 && y.nil?
          y = x
          raise ArgumentError, 'expected a sequence of plot values' unless y.respond_to?(:length)

          x = linspace(1, y.length, y.length)
        elsif y.respond_to?(:call)
          y = plot_arg(x.to_a.map { |value| y.call(value) })
        end
        [x, y, z, c, spec]
      end
    end

    def plot_arg(arg)
      if arg.is_a?(Array)
        arg.include?(nil) ? arg.map { |value| value.nil? ? Float::NAN : value } : arg
      elsif narray?(arg) || arg.nil? || arg.respond_to?(:call)
        arg
      elsif arg.respond_to?(:to_a)
        # Convert an Array-like class such as Daru::Vector to an Array
        arg.to_a
      else
        arg
      end
    end

    def narray?(data)
      GRCommons::GRCommonUtils.narray?(data)
    end
  end

  class << self
    # Draw one or more line plots. Pass a single sequence to plot its values
    # against indices starting at 1, or pass x and y to supply both coordinates.
    # Group each series in an array to plot several series on the same axes.
    #
    # @example Plot two series with different line specifications
    #   x = [0, 1, 2]
    #   GR.plot([x, [0, 1, 4], 'b-'], [x, [0, 2, 4], 'r--'], labels: ['Squares', 'Double'])
    # @return [GR::Plot] The plot that was drawn
    def plot(*args)
      create_plot(:line, *args)
    end

    # (Plot) Draw one or more step or staircase plots.
    def step(*args)
      create_plot(:step, *args)
    end

    # (Plot) Draw one or more step or staircase plots.
    def stairs(*args)
      create_plot(:stairs, *args)
    end

    # (Plot) Draw one or more scatter plots.
    def scatter(*args)
      create_plot(:scatter, *args)
    end

    # (Plot) Draw a stem plot.
    def stem(*args)
      create_plot(:stem, *args)
    end

    # (Plot)
    def polarhistogram(data, kv = {})
      edges, counts = hist(data, kv[:nbins] || 0)
      create_plot(:polarhist, kv) do |plt|
        plt.args = [[edges, counts, nil, nil, '']]
      end
    end

    # Draw a heatmap from a matrix whose rows correspond to y and columns to x.
    # Supply increasing x and y coordinates to place the cells explicitly.
    # Each coordinate sequence can contain one center per cell or one extra
    # value to give all cell edges.
    #
    # @example Draw a rectangular grid with explicit cell edges
    #   GR.heatmap([0, 1, 3, 6], [0, 2, 5], [[1, 2, 3], [4, 5, 6]])
    # @return [GR::Plot] The plot that was drawn
    def heatmap(*args)
      cartesian_heatmap(:heatmap, *args)
    end

    # Draw a heatmap using the nonuniform cell renderer. Matrix layout and
    # coordinate arguments are the same as in {GR.heatmap}.
    def nonuniformheatmap(*args)
      cartesian_heatmap(:nonuniformheatmap, *args)
    end

    # Draw a polar heatmap. Matrix rows correspond to radius and columns to
    # angle. Pass an angle vector in radians and a nonnegative radius vector
    # before the matrix to supply explicit centers or edges.
    def polarheatmap(*args)
      polar_heatmap(:polarheatmap, *args)
    end

    # Draw a polar heatmap using the nonuniform cell renderer. Matrix layout
    # and coordinate arguments are the same as in {GR.polarheatmap}.
    def nonuniformpolarheatmap(*args)
      polar_heatmap(:nonuniformpolarheatmap, *args)
    end

    alias _contour_ contour
    # (Plot) Draw a contour plot.
    def contour(*args)
      create_plot(:contour, *format_xyzc(false, *args))
    end

    alias _contourf_ contourf
    # (Plot) Draw a filled contour plot.
    def contourf(*args)
      create_plot(:contourf, *format_xyzc(false, *args))
    end

    alias _hexbin_ hexbin
    # (Plot) Draw a hexagon binning plot.
    def hexbin(*args)
      create_plot(:hexbin, *args)
    end

    # Draw contour lines from scattered x, y, and z samples, or from a matrix
    # of heights whose rows correspond to y and columns to x. Set `levels:`
    # to the number of levels or to a sequence of finite contour heights.
    #
    # @example Draw contours at two specified heights
    #   GR.tricont([0, 1, 0], [0, 0, 1], [0, 2, 4], levels: [1, 3])
    def tricont(*args)
      create_plot(:tricont, *format_xyzc(true, *args))
    end

    # (Plot) Draw a three-dimensional wireframe plot.
    def wireframe(*args)
      create_plot(:wireframe, *format_xyzc(false, *args))
    end

    # (Plot) Draw a three-dimensional surface plot.
    alias _surface_ surface
    def surface(*args)
      create_plot(:surface, *format_xyzc(false, *args))
    end

    # Draw a polar plot with angles in radians and their corresponding radii.
    def polar(*args)
      create_plot(:polar, *args)
    end

    # (Plot) Draw a triangular surface plot.
    def trisurf(*args)
      create_plot(:trisurf, *format_xyzc(true, *args))
    end

    # (Plot) Draw one or more three-dimensional line plots.
    def plot3(*args)
      create_plot(:plot3, *args)
    end

    # (Plot) Draw one or more three-dimensional scatter plots.
    def scatter3(*args)
      create_plot(:scatter3, *args)
    end

    alias _shade_ shade
    # (Plot)
    def shade(*args)
      create_plot(:shade, *args)
    end

    # Render a three-dimensional volume.
    #
    # @param v [Array, Numo::NArray] A nonempty finite grid in x, y, z order
    # @param kv [Hash] Plot options
    # @option kv [Integer] :algorithm (0) 0 for emission, 1 for absorption,
    #   or 2 for maximum intensity projection
    def volume(v, kv = {})
      v = Numo::DFloat.cast(v) if narray?(v)
      grid = GR::Plot::Rendering::Grid
      unless grid.volume_shape(v) && grid.finite_volume?(v)
        raise ArgumentError, 'expected a nonempty finite three-dimensional volume'
      end
      if kv[:algorithm] && ![0, 1, 2].include?(kv[:algorithm])
        raise ArgumentError, 'unknown volume rendering algorithm'
      end

      create_plot(:volume, kv) do |plt|
        plt.args = [[nil, nil, nil, v, '']]
      end
    end

    # (Plot) Draw a bar plot.
    def barplot(*args)
      kv = args.last.is_a?(Hash) ? args.pop : {}
      if args.length == 2
        labels, heights = args
      elsif args.length == 1
        heights = args[0]
        labels = (1..heights.length).map(&:to_s)
      else
        raise ArgumentError
      end

      raise ArgumentError, 'bar labels and heights must have the same length' unless labels.length == heights.length

      wc, hc = barcoordinates(heights, kv)
      horizontal = kv[:horizontal]

      create_plot(:bar, kv) do |plt|
        if horizontal
          plt.args = [[hc, wc, nil, nil, '']]
          plt.kvs[:yticks] = [1, 1]
          plt.kvs[:yticklabels] = labels.to_a.map(&:to_s)
        else
          plt.args = [[wc, hc, nil, nil, '']]
          plt.kvs[:xticks] = [1, 1]
          plt.kvs[:xticklabels] = labels.to_a.map(&:to_s)
        end
      end
    end

    # (Plot) Draw a histogram.
    def histogram(series, kv = {})
      horizontal = kv[:horizontal]
      logarithmic = if kv[:ax] && kv[:window] && kv[:scale]
                      log_option = horizontal ? GR::OPTION_Y_LOG : GR::OPTION_X_LOG
                      kv[:scale] & log_option != 0
                    else
                      kv[horizontal ? :ylog : :xlog]
                    end
      edges, counts = hist(series, kv[:nbins] || 0, logarithmic: logarithmic)
      create_plot(:hist, kv) do |plt|
        x, y = horizontal ? [counts, edges] : [edges, counts]
        plt.args = [[x, y, nil, nil, '']]
      end
    end

    # Draw an image from a file or color a two-dimensional matrix with the current colormap.
    #
    # @param img [String, Pathname, Array, Numo::NArray] Image path or matrix with
    #   one row per image row
    # @param kv [Hash] Plot options
    def imshow(img, kv = {})
      img = img.to_path if img.respond_to?(:to_path)
      if img.is_a?(String)
        raise ArgumentError, "could not read image: #{img}" unless File.file?(img) && File.readable?(img)
      else
        img = plot_matrix(img)
      end
      create_plot(:imshow, kv) do |plt|
        plt.args = [[nil, nil, img, nil, '']]
      end
    end

    # Draw an isosurface from a rectangular grid with at least two samples
    # per axis.
    #
    # @param v [Array, Numo::NArray] Finite voxel data in x, y, z order
    # @param kv [Hash] Plot options
    # @option kv [Numeric] :isovalue (0.5) The height of the isosurface
    # @option kv [Integer, Array] :color A GR color index or three RGB components from 0 to 1
    def isosurface(v, kv = {})
      v = Numo::DFloat.cast(v) if narray?(v)
      grid = GR::Plot::Rendering::Grid
      shape = grid.volume_shape(v)
      unless shape && shape.all? { |length| length >= 2 } && grid.finite_volume?(v)
        raise ArgumentError, 'isosurface data must be a finite three-dimensional grid with at least two samples per axis'
      end
      if kv[:isovalue] && !kv[:isovalue].finite?
        raise ArgumentError, 'isovalue must be finite'
      end

      create_plot(:isosurface, kv) do |plt|
        plt.args = [[nil, nil, v, nil, '']]
      end
    end

    # Return options that let the next plotting call reuse the previous axes.
    #
    # @example Add another series to an existing plot
    #   GR.plot([0, 1, 4], ylim: [0, 4])
    #   GR.plot([0, 2, 3], GR.hold)
    # @return [Hash] Options to pass to a plotting call
    def hold(flag = true)
      plt = GR::Plot.last_plot
      return { ax: false, clear: true } unless flag && plt&.kvs&.[](:window)

      plt.kvs.slice(:window, :viewport, :subplot, :size, :figsize, :dpi, :scale,
                    :xaxis, :yaxis, :zaxis, :zrange, :crange, :rotation, :tilt).merge(ax: true, clear: false)
    end

    # Return the options for a subplot in a grid. Positions start at 1 in the
    # top-left corner and run left to right, then top to bottom.
    #
    # @param nr [Integer] Number of rows
    # @param nc [Integer] Number of columns
    # @param p [Integer, Range, Array<Integer>] Position or selection of grid positions.
    #   Multiple positions span the rectangle that contains them.
    # @param kv [Hash] Options to merge into the subplot, such as `title:` or `update:`
    # @return [Hash] Options to pass to a plotting call
    def subplot(nr, nc, p, kv = {})
      unless [nr, nc].all? { |dimension| dimension.is_a?(Integer) && dimension.positive? }
        raise ArgumentError, 'subplot dimensions must be positive integers'
      end

      p = p.is_a?(Integer) ? [p] : p.to_a
      unless !p.empty? && p.all? { |index| index.is_a?(Integer) && index.between?(1, nr * nc) }
        raise ArgumentError, 'subplot indices must be within the subplot grid'
      end

      xmin = 1
      xmax = 0
      ymin = 1
      ymax = 0
      p.each do |i|
        r = (nr - (i - 1) / nc).to_f
        c = ((i - 1) % nc + 1).to_f
        xmin = [xmin, (c - 1) / nc].min
        xmax = [xmax, c / nc].max
        ymin = [ymin, (r - 1) / nr].min
        ymax = [ymax, r / nr].max
      end
      {
        subplot: [xmin, xmax, ymin, ymax],
        clear: p.include?(1),
        update: p.include?(nr * nc)
      }.merge kv
    end

    # Save the current figure, including its subplots and overlays. The file
    # extension selects the GR output format. Available formats depend on
    # the native GR installation.
    #
    # @param filename [String, Pathname] Output filename, for example `figure.svg`
    # @param kv [Hash] Options to apply to the last plot during export
    # @return [Array<GR::Plot>] The plots exported to the file
    def savefig(filename, kv = {})
      last_plot = GR::Plot.last_plot
      raise ArgumentError, 'no figure has been drawn' unless last_plot

      plots = GR::Plot.figure_plots
      plots = [last_plot] unless plots.last.equal?(last_plot)
      rendering_plots = plots.map do |plot|
        options = plot.kvs.dup
        if options.delete(:panzoom)
          options[:xlim] = options[:window][0..1]
          options[:ylim] = options[:window][2..3]
        end
        options.merge!(kv) if plot.equal?(last_plot)
        plot.send(:rendering_plot, options)
      end
      GR::Plot::Rendering::Figure.new(rendering_plots).save(filename)
      plots
    end

    private

    def create_plot(type, *args)
      plt = GR::Plot.new(*args)
      plt.kvs[:kind] = type
      yield(plt) if block_given?
      plt.plot_data
      plt
    end

    def cartesian_heatmap(kind, *args)
      kv = args.last.is_a?(Hash) ? args.pop : {}
      case args.length
      when 1
        z = plot_matrix(args.first)
        height, width = GR::Plot::Rendering::Grid.matrix_shape(z)
        x = (1..width).to_a
        y = (1..height).to_a
      when 3
        x, y, z = args
        z = plot_matrix(z)
        height, width = GR::Plot::Rendering::Grid.matrix_shape(z)
      else
        raise ArgumentError, 'expected a matrix or x, y and a matrix'
      end
      x = heatmap_edges(x, width)
      y = heatmap_edges(y, height)

      create_plot(kind, kv) do |plt|
        plt.args = [[x, y, z, nil, '']]
      end
    end

    def polar_heatmap(kind, *args)
      kv = args.last.is_a?(Hash) ? args.pop : {}
      case args.length
      when 1
        z = plot_matrix(args.first)
        height, width = GR::Plot::Rendering::Grid.matrix_shape(z)
        angles = (0..width).map { |i| i.to_f / width * 2 * Math::PI }
        radii = (0..height).map { |i| i.to_f / height }
      when 3
        angles, radii, z = args
        z = plot_matrix(z)
        height, width = GR::Plot::Rendering::Grid.matrix_shape(z)
        raise ArgumentError, 'polar heatmap radii must be nonnegative' if radii.first.negative?

        angles = heatmap_edges(angles, width)
        radii = heatmap_edges(radii, height)
        radii[0] = [radii[0], 0].max
      else
        raise ArgumentError, 'expected a matrix or angles, radii and a matrix'
      end

      create_plot(kind, kv) do |plt|
        plt.args = [[angles, radii, z, nil, '']]
      end
    end

    def heatmap_edges(coordinates, count)
      values = coordinates.to_a
      unless [count, count + 1].include?(values.length) &&
             values.all? { |value| value.is_a?(Numeric) && value.finite? } &&
             values.each_cons(2).all? { |left, right| left < right }
        raise ArgumentError, 'heatmap coordinates must be increasing cell centers or edges'
      end
      return values if values.length == count + 1
      return [values.first - 0.5, values.first + 0.5] if count == 1

      midpoints = values.each_cons(2).map { |left, right| left + (right - left) / 2.0 }
      [2 * values.first - midpoints.first, *midpoints, 2 * values.last - midpoints.last]
    end

    def format_xyzc(triangular, *args)
      kv = args.last.is_a?(Hash) ? args.pop : {}
      first = args.first
      if args.length == 1 && (narray?(first) || rectangular_rows?(first))
        series = [args]
      elsif args.all? { |arg| arg.is_a?(Array) && (arg.first.is_a?(Array) || narray?(arg.first)) }
        series = args
      else
        series = [args]
      end

      series = series.map do |values|
        if values.length == 1
          z = plot_matrix(values.first)
          height, width = GR::Plot::Rendering::Grid.matrix_shape(z)
          x = (1..width).to_a
          y = (1..height).to_a
        else
          x, y, z = values
          z = plot_matrix(z) if z.is_a?(Array) && z.any?(Array)
        end

        if z.respond_to?(:call)
          z = plot_matrix(y.to_a.map { |yi| x.to_a.map { |xi| z.call(xi, yi) } })
        end

        matrix_shape = GR::Plot::Rendering::Grid.matrix_shape(z)
        if matrix_shape
          unless x && y && matrix_shape == [y.length, x.length]
            raise ArgumentError, 'grid shape must match the y and x coordinate lengths'
          end
          if triangular
            x, y = [x.to_a * y.length, y.to_a.flat_map { |value| Array.new(x.length, value) }]
            z = z.flatten
          end
        elsif !x || !y || !z || (narray?(z) && z.ndim != 1) ||
              (triangular ? x.length != z.length || y.length != z.length :
                z.length != x.length * y.length && (x.length != z.length || y.length != z.length))
          raise ArgumentError, 'expected x, y and z coordinates with matching dimensions'
        end
        [x, y, z, *values.drop(3)]
      end
      [*series, kv]
    end

    def rectangular_rows?(value)
      value.is_a?(Array) && !value.empty? && value.all? do |row|
        row.is_a?(Array) && row.none? { |entry| entry.is_a?(Array) || narray?(entry) }
      end
    end

    def plot_matrix(data)
      if GR::Plot::Rendering::Grid.matrix_shape(data)
        return data if narray?(data)

        return data.map { |row| row.map { |value| value.nil? ? Float::NAN : Float(value) } }
      end
      raise ArgumentError, 'expected a nonempty two-dimensional matrix'
    end

    def hist(x, nbins = 0, logarithmic: false)
      GR::Plot::Histogram.hist(x, nbins, logarithmic: logarithmic)
    end

    def barcoordinates(heights, kv = {})
      barwidth = kv[:barwidth] || 0.8
      baseline = kv[:baseline] || 0.0
      halfw = barwidth / 2.0
      wc = []
      hc = []
      heights.each_with_index do |value, i|
        wc << (i + 1) - halfw
        wc << (i + 1) + halfw
        hc << baseline
        hc << value
      end
      [wc, hc]
    end
  end
end
