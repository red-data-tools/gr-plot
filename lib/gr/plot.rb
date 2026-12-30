# frozen_string_literal: true

require 'gr'
require_relative 'plot/version'
autoload :GR3, 'gr3'

# FIXME: Plot should not depend on Numo::Narrray unless the GR3 module is required.
# Note: The Plot class has a linspace function that is independent of Numo..
require 'numo/narray'
require_relative 'plot/histogram'

module GR
  # This class offers a simple, matlab-style API built on top of the GR package.
  # The class name Plot may be changed in the future.
  class Plot
    # Why is the Plot class NOT object-oriented?
    #
    # Because the code here is mainly ported from GR.jl.
    # https://github.com/jheinen/GR.jl/blob/master/src/jlgr.jl
    #
    # The Python implementation is also Julia compliant.
    # https://github.com/sciapp/python-gr
    #
    # Julia is not an object-oriented language (at least in 2019).
    # So, you will see many if branches here.
    # This is not the Ruby code style. But it WORKS.
    #
    # I want to thank Josef Heinen(@jheinen), the creator of GR.jl
    # and Florian Rhiem(@FlorianRhiem), the creator of python-gr.
    #
    # If you are interested in an object-oriented implementation,
    # See rubyplot.
    # https://github.com/SciRuby/rubyplot

    # Plot kinds conform to GR.jl
    PLOT_KIND = %i[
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

    FONTS = {
      times_roman: 101,
      times_italic: 102,
      times_bold: 103,
      times_bolditalic: 104,
      helvetica_regular: 105,
      helvetica_oblique: 106,
      helvetica_bold: 107,
      helvetica_boldoblique: 108,
      courier_regular: 109,
      courier_oblique: 110,
      courier_bold: 111,
      courier_boldoblique: 112,
      symbol: 113,
      bookman_light: 114,
      bookman_lightitalic: 115,
      bookman_demi: 116,
      bookman_demiitalic: 117,
      newcenturyschlbk_roman: 118,
      newcenturyschlbk_italic: 119,
      newcenturyschlbk_bold: 120,
      newcenturyschlbk_bolditalic: 121,
      avantgarde_book: 122,
      avantgarde_bookoblique: 123,
      avantgarde_demi: 124,
      avantgarde_demioblique: 125,
      palatino_roman: 126,
      palatino_italic: 127,
      palatino_bold: 128,
      palatino_bolditalic: 129,
      zapfchancery_mediumitalic: 130,
      zapfdingbats: 131,
      cmuserif_math: 232, # original: cmuserif-math
      dejavusans: 233,
      stix_two_math: 234
    }.freeze

    THETA_ZERO_LOCATION = {
      'E' => 0,
      'N' => Math::PI / 2,
      'W' => Math::PI,
      'S' => 1.5 * Math::PI
    }.freeze

    COLORS = [
      [0xffffff, 0x000000, 0xff0000, 0x00ff00, 0x0000ff, 0x00ffff, 0xffff00, 0xff00ff],
      [0x282c34, 0xd7dae0, 0xcb4e42, 0x99c27c, 0x85a9fc, 0x5ab6c1, 0xd09a6a, 0xc57bdb],
      [0xfdf6e3, 0x657b83, 0xdc322f, 0x859900, 0x268bd2, 0x2aa198, 0xb58900, 0xd33682],
      [0x002b36, 0x839496, 0xdc322f, 0x859900, 0x268bd2, 0x2aa198, 0xb58900, 0xd33682]
    ].freeze

    DISTINCT_CMAP = [0, 1, 984, 987, 989, 983, 994, 988].freeze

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

      @scheme     = self.class.scheme
      @background = 0xffffff
      # @handle     = nil           # This variable will be used in gr_meta

    end

    def set_viewport(kind, subplot)
      mwidth, mheight, width, height = GR.inqdspsize
      if kvs.has_key?(:figsize)
        w, h = kvs[:figsize]
        if w < 2 && h < 2
          w = width * w / mwidth
          h = height * h / mheight
        end
      else
        dpi = kvs[:dpi]
        dpi ||= (width / mwidth * 0.0254).round
        if dpi > 200
          w, h = kvs[:size].map { |i| i * dpi / 100.0 }
        else
          w, h = kvs[:size]
        end
      end

      vp = subplot.clone.map(&:to_f)

      if w > h
        ratio = w / h.to_f
        msize = mwidth * w / width
        GR.setwsviewport(0, msize, 0, msize / ratio)
        GR.setwswindow(0, 1, 0, 1 / ratio)
        vp[2] /= ratio
        vp[3] /= ratio
      else
        ratio = h / w.to_f
        msize = mheight * h / height
        GR.setwsviewport(0, msize / ratio, 0, msize)
        GR.setwswindow(0, 1 / ratio, 0, 1)
        vp[0] /= ratio
        vp[1] /= ratio
      end

      if %i[wireframe surface plot3 scatter3 trisurf volume].include?(kind)
        extent = [vp[1] - vp[0], vp[3] - vp[2]].min
        vp1 = 0.5 * (vp[0] + vp[1] - extent)
        vp2 = 0.5 * (vp[0] + vp[1] + extent)
        vp3 = 0.5 * (vp[2] + vp[3] - extent)
        vp4 = 0.5 * (vp[2] + vp[3] + extent)
      else
        vp1, vp2, vp3, vp4 = vp
      end

      left_margin = kvs.has_key?(:ylabel) ? 0.05 : 0
      right_margin = if %i[contour contourf tricont hexbin heatmap nonuniformheatmap polarheatmap
                           nonuniformpolarheatmap surface trisurf volume].include?(kind)
                       (vp2 - vp1) * 0.1
                     else
                       0
                     end
      bottom_margin = kvs.has_key?(:xlabel) ? 0.05 : 0
      top_margin = kvs.has_key?(:title) ? 0.075 : 0

      viewport = [vp1 + (0.075 + left_margin) * (vp2 - vp1),
                  vp1 + (0.95 - right_margin) * (vp2 - vp1),
                  vp3 + (0.075 + bottom_margin) * (vp4 - vp3),
                  vp3 + (0.975 - top_margin) * (vp4 - vp3)]

      if %i[line step stairs scatter stem].include?(kind) && kvs[:labels]
        location = kvs[:location] || 1
        if [11, 12, 13].include?(location)
          w_legend, _h_legend = legend_size
          viewport[1] -= w_legend + 0.1
        end
      end

      if %i[polar polarhist polarheatmap nonuniformpolarheatmap].include?(kind)
        xmin, xmax, ymin, ymax = viewport
        xcenter = 0.5 * (xmin + xmax)
        ycenter = 0.5 * (ymin + ymax)
        r = 0.45 * [xmax - xmin, ymax - ymin].min
        if kvs.has_key?(:title)
          r *= 0.975
          ycenter -= 0.025 * r
        end
        viewport[0] = xcenter - r
        viewport[1] = xcenter + r
        viewport[2] = ycenter - r
        viewport[3] = ycenter + r
      end

      viewport = kvs[:viewport] if kvs[:ax] && kvs[:window] && kvs[:viewport]
      GR.setviewport(*viewport)

      kvs[:viewport] = viewport
      kvs[:vp]       = vp
      kvs[:ratio]    = ratio

      return unless kvs[:backgroundcolor]

      GR.savestate
      GR.selntran(0)
      GR.setfillintstyle(GR::INTSTYLE_SOLID)
      GR.setfillcolorind(kvs[:backgroundcolor])
      GR.fillrect(*vp)
      GR.selntran(1)
      GR.restorestate
    end

    def set_window(kind)
      scale = 0
      unless %i[polar polarhist polarheatmap nonuniformpolarheatmap].include?(kind)
        scale |= GR::OPTION_X_LOG  if kvs[:xlog]
        scale |= GR::OPTION_Y_LOG  if kvs[:ylog]
        scale |= GR::OPTION_Z_LOG  if kvs[:zlog]
        scale |= GR::OPTION_FLIP_X if kvs[:xflip]
        scale |= GR::OPTION_FLIP_Y if kvs[:yflip]
        scale |= GR::OPTION_FLIP_Z if kvs[:zflip]
      end
      kvs[:scale] = scale

      minmax(kind)
      if kvs[:panzoom]
        xmin, xmax, ymin, ymax = GR.panzoom(*kvs[:panzoom])
        kvs[:xrange] = [xmin, xmax]
        kvs[:yrange] = [ymin, ymax]
      end

      major_count = if %i[wireframe surface plot3 scatter3 polar polarhist
                          polarheatmap nonuniformpolarheatmap trisurf volume].include?(kind)
                      2
                    else
                      5
                    end

      kvs[:xticks] = [kvs[:xticks], major_count] if kvs[:xticks].is_a? Numeric
      kvs[:yticks] = [kvs[:yticks], major_count] if kvs[:yticks].is_a? Numeric
      kvs[:zticks] = [kvs[:zticks], major_count] if kvs[:zticks].is_a? Numeric

      xmin, xmax = kvs[:xrange]
      if kind == :hist && kvs[:horizontal] && !kvs[:xlim]&.first
        xmin = (scale & GR::OPTION_X_LOG) == 0 ? 0 : 1
      end
      xtick, majorx = if (scale & GR::OPTION_X_LOG) == 0
                        if !kvs.has_key?(:xlim) && !kvs[:panzoom] &&
                           !%i[heatmap nonuniformheatmap polarheatmap nonuniformpolarheatmap].include?(kind)
                          xmin, xmax = GR.adjustlimits(xmin, xmax)
                        end
                        if kvs.has_key?(:xticks)
                          kvs[:xticks]
                        else
                          [auto_tick(xmin, xmax) / major_count, major_count]
                        end
                      else
                        [1, 1]
                      end
      xorg = (scale & GR::OPTION_FLIP_X) == 0 ? [xmin, xmax] : [xmax, xmin]
      kvs[:xaxis] = xtick, xorg, majorx

      ymin, ymax = kvs[:yrange]
      ymin = 0 if %i[polarhist polarheatmap nonuniformpolarheatmap].include?(kind) && !kvs[:ylim]&.first
      if kind == :hist && !kvs[:horizontal] && !kvs[:ylim]&.first
        ymin = (scale & GR::OPTION_Y_LOG) == 0 ? 0 : 1
      end
      ytick, majory = if (scale & GR::OPTION_Y_LOG) == 0
                        if !kvs.has_key?(:ylim) && !kvs[:panzoom] &&
                           !%i[heatmap nonuniformheatmap polarheatmap nonuniformpolarheatmap].include?(kind)
                          ymin, ymax = GR.adjustlimits(ymin, ymax)
                        end
                        if kvs.has_key?(:yticks)
                          kvs[:yticks]
                        else
                          [auto_tick(ymin, ymax) / major_count, major_count]
                        end
                      else
                        [1, 1]
                      end
      yorg = (scale & GR::OPTION_FLIP_Y) == 0 ? [ymin, ymax] : [ymax, ymin]
      kvs[:yaxis] = ytick, yorg, majory

      if %i[wireframe surface plot3 scatter3 trisurf volume].include?(kind)
        zmin, zmax = kvs[:zrange]
        ztick, majorz = if (scale & GR::OPTION_Z_LOG) == 0
                          zmin, zmax = GR.adjustlimits(zmin, zmax) unless kvs.has_key?(:zlim)
                          if kvs.has_key?(:zticks)
                            kvs[:zticks]
                          else
                            [auto_tick(zmin, zmax) / major_count, major_count]
                          end
                        else
                          [1, 1]
                        end
        zorg = (scale & GR::OPTION_FLIP_Z) == 0 ? [zmin, zmax] : [zmax, zmin]
        kvs[:zaxis] = ztick, zorg, majorz
      end

      kvs[:window] = xmin, xmax, ymin, ymax
      apply_window(kind, [zmin, zmax])
    end

    def apply_window(kind, zrange = kvs[:zaxis]&.[](1)&.minmax || kvs[:zrange])
      xmin, xmax, ymin, ymax = kvs[:window]
      GR.setscale(0)
      if %i[polar polarhist polarheatmap nonuniformpolarheatmap].include?(kind)
        GR.setwindow(-1, 1, -1, 1)
        GR.setclipregion(GR::REGION_ELLIPSE)
      else
        GR.setwindow(xmin, xmax, ymin, ymax)
        GR.setclipregion(GR::REGION_RECTANGLE)
      end
      if %i[wireframe surface plot3 scatter3 trisurf volume].include?(kind)
        rotation = kvs[:rotation] || 40
        tilt = kvs[:tilt] || 60
        GR.setwindow3d(xmin, xmax, ymin, ymax, *zrange)
        GR.setspace3d(-rotation, tilt, 30, 0)
      end
      GR.setscale(kvs[:scale])
    end


    def draw_axes(kind, pass = 1)
      viewport = kvs[:viewport]
      vp = kvs[:vp]
      xtick, xorg, majorx = kvs[:xaxis]
      ytick, yorg, majory = kvs[:yaxis]
      drawgrid = kvs.has_key?(:grid) ? kvs[:grid] : true
      xtick = 10 if kvs[:scale] & GR::OPTION_X_LOG != 0
      ytick = 10 if kvs[:scale] & GR::OPTION_Y_LOG != 0
      GR.setlinecolorind(1)
      diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
      GR.setlinewidth(1)
      ticksize = 0.0075 * diag
      if %i[wireframe surface plot3 scatter3 trisurf volume].include?(kind)
        charheight = [0.024 * diag, 0.012].max
        GR.setcharheight(charheight)
        ztick, zorg, majorz = kvs[:zaxis]
        rotation = kvs[:rotation] || 40
        tilt = kvs[:tilt] || 60
        zi = tilt >= 0 && tilt <= 90 ? 0 : 1 # Julia: 1-based index -> Ruby: 0-based index
        xlabel = (kvs[:xlabel] || '').to_s
        ylabel = (kvs[:ylabel] || '').to_s
        zlabel = (kvs[:zlabel] || '').to_s
        GR.setcharheight(charheight * 1.5)
        GR.settitles3d(xlabel, ylabel, zlabel)
        GR.setcharheight(charheight)
        if pass == 1 && drawgrid
          if rotation >= 0 && rotation < 90
            GR.grid3d(xtick, 0, ztick, xorg[0], yorg[1], zorg[zi], 2, 0, 2)
            GR.grid3d(0, ytick, 0, xorg[0], yorg[1], zorg[zi], 0, 2, 0)
          elsif rotation >= 90 && rotation < 180
            GR.grid3d(xtick, 0, ztick, xorg[1], yorg[1], zorg[zi], 2, 0, 2)
            GR.grid3d(0, ytick, 0, xorg[1], yorg[1], zorg[zi], 0, 2, 0)
          elsif rotation >= 180 && rotation < 270
            GR.grid3d(xtick, 0, ztick, xorg[1], yorg[0], zorg[zi], 2, 0, 2)
            GR.grid3d(0, ytick, 0, xorg[1], yorg[0], zorg[zi], 0, 2, 0)
          else
            GR.grid3d(xtick, 0, ztick, xorg[0], yorg[0], zorg[0], 2, 0, 2)
            GR.grid3d(0, ytick, 0, xorg[0], yorg[0], zorg[zi], 0, 2, 0)
          end
        elsif rotation >= 0 && rotation < 90
          GR.axes3d(xtick, 0, ztick, xorg[0], yorg[0], zorg[zi], majorx, 0, majorz, -ticksize)
          GR.axes3d(0, ytick, 0, xorg[1], yorg[0], zorg[zi], 0, majory, 0, ticksize)
        elsif rotation >= 90 && rotation < 180
          GR.axes3d(0, 0, ztick, xorg[0], yorg[1], zorg[zi], 0, 0, majorz, -ticksize)
          GR.axes3d(xtick, ytick, 0, xorg[0], yorg[0], zorg[zi], majorx, majory, 0, -ticksize)
        elsif rotation >= 180 && rotation < 270
          GR.axes3d(xtick, 0, ztick, xorg[1], yorg[1], zorg[zi], majorx, 0, majorz, ticksize)
          GR.axes3d(0, ytick, 0, xorg[0], yorg[0], zorg[zi], 0, majory, 0, -ticksize)
        else
          GR.axes3d(0, 0, ztick, xorg[1], yorg[0], zorg[zi], 0, 0, majorz, -ticksize)
          GR.axes3d(xtick, ytick, 0, xorg[1], yorg[1], zorg[zi], majorx, majory, 0, ticksize)
        end
      else
        charheight = [0.018 * diag, 0.012].max
        GR.setcharheight(charheight)
        if %i[heatmap nonuniformheatmap shade contourf].include?(kind)
          ticksize = -ticksize
          drawgrid = false if kind == :shade
        end
        if kvs.has_key?(:xticklabels) || kvs.has_key?(:yticklabels)
          GR.grid(xtick, ytick, 0, 0, majorx, majory) if drawgrid
          fx = if kvs.has_key?(:xticklabels)
                 GRCommons::Fiddley::Function.new(
                   :void, %i[double double string double]
                 ) do |x, y, _svalue, value|
                   idx = value.round - 1
                   label = if idx >= 0 && idx < kvs[:xticklabels].size
                             kvs[:xticklabels][idx]
                           else
                             ''
                           end
                   GR.textext(x, y, label)
                 end
               else
                 GRCommons::Fiddley::Function.new(
                   :void, %i[double double string double]
                 ) do |x, y, _svalue, value|
                   GR.textext(x, y, value.to_s)
                 end
               end
          fy = if kvs.has_key?(:yticklabels)
                 GRCommons::Fiddley::Function.new(
                   :void, %i[double double string double]
                 ) do |x, y, _svalue, value|
                   idx = value.round - 1
                   label = if idx >= 0 && idx < kvs[:yticklabels].size
                             kvs[:yticklabels][idx]
                           else
                             ''
                           end
                   GR.textext(x, y, label)
                 end
               else
                 GRCommons::Fiddley::Function.new(
                   :void, %i[double double string double]
                 ) do |x, y, _svalue, value|
                   GR.textext(x, y, value.to_s)
                 end
               end
          GR.axeslbl(xtick, ytick, xorg[0], yorg[0], majorx, majory, ticksize, fx, fy)
        else
          x_axis = GR.axis('X', tick: xtick, org: xorg[0], major_count: majorx, tick_size: ticksize)
          y_axis = GR.axis('Y', tick: ytick, org: yorg[0], major_count: majory, tick_size: ticksize)
          options = GR::AXES_SIMPLE_AXES | GR::AXES_TWIN_AXES
          options |= GR::AXES_WITH_GRID if drawgrid
          GR.drawaxes(x_axis, y_axis, options)
        end
      end

      if kvs.has_key?(:title)
        GR.savestate
        GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
        text(0.5 * (viewport[0] + viewport[1]), vp[3], kvs[:title].to_s)
        GR.restorestate
      end
      return if %i[wireframe surface plot3 scatter3 trisurf volume].include?(kind)

      if kvs.has_key?(:xlabel)
        GR.savestate
        GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_BOTTOM)
        text(0.5 * (viewport[0] + viewport[1]), vp[2] + 0.5 * charheight, kvs[:xlabel].to_s)
        GR.restorestate
      end
      return unless kvs.has_key?(:ylabel)

      GR.savestate
      GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
      GR.setcharup(-1, 0)
      text(vp[0] + 0.5 * charheight, 0.5 * (viewport[2] + viewport[3]), kvs[:ylabel].to_s)
      GR.restorestate
    end

    def draw_polar_axes(pass = 1)
      viewport = kvs[:viewport]
      vp = kvs[:vp]
      diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
      charheight = [0.018 * diag, 0.012].max

      window = kvs[:window]
      rmin = window[2]
      rmax = window[3]

      GR.savestate
      GR.setcharheight(charheight)
      GR.setlinetype(GR::LINETYPE_SOLID)

      tick = auto_tick(rmin, rmax)
      n = ((rmax - rmin) / tick).truncate
      if n <= 4
        tick /= 2.0
        n *= 2
      end

      if pass == 1
        GR.selntran(1)
        (n + 1).times do |i|
          r = i.to_f * tick / (rmax - rmin)
          if r > 0 && r < 1
            if i.even?
              GR.setlinecolorind(88)
              GR.drawarc(-r, r, -r, r, 0, 360)
            else
              GR.setlinecolorind(90)
              GR.drawarc(-r, r, -r, r, 0, 360)
            end
          end
        end
        GR.setclip(0)
        GR.setlinecolorind(88)
        GR.drawarc(-1, 1, -1, 1, 0, 360)

        GR.setclip(1)
        sign = (kvs[:theta_direction] || 1) > 0 ? 1 : -1
        offs = THETA_ZERO_LOCATION[kvs[:theta_zero_location] || 'E']
        0.step(by: 45, to: 315) do |alpha|
          sinf = Math.sin((alpha * sign) * Math::PI / 180 + offs)
          cosf = Math.cos((alpha * sign) * Math::PI / 180 + offs)
          GR.setlinecolorind(88)
          GR.polyline([cosf, 0], [sinf, 0])
          GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_HALF)
          x, y = GR.wctondc(1.1 * cosf, 1.1 * sinf)
          GR.textext(x, y, "#{alpha}^o")
        end

        if kvs.has_key?(:title)
          GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
          text(0.5 * (viewport[0] + viewport[1]), vp[3] - 0.02, kvs[:title].to_s)
        end
      end

      if pass == 2
        start = (rmin / tick).floor.truncate
        (n + 1).times do |i|
          j = start + i
          next unless j * tick >= rmin

          r = i.to_f * tick / (rmax - rmin)
          next unless i.even?

          GR.settextalign(GR::TEXT_HALIGN_LEFT, GR::TEXT_VALIGN_HALF)
          x, y = GR.wctondc(0.05, r)
          fmt = GR.getformat(start, rmin, rmax, tick, 2)
          s = GR.ftoa(j * tick, fmt)
          GR.text(x, y, s)
        end
      end

      GR.restorestate
    end

    def plot_polar(θ, ρ, mask = 0)
      window = kvs[:window]
      rmin = window[2]
      rmax = window[3]
      sign = (kvs[:theta_direction] || 1) > 0 ? 1 : -1
      offs = THETA_ZERO_LOCATION[kvs[:theta_zero_location] || 'E']
      ρ = ρ.map { |i| (i - rmin) / (rmax - rmin) }
      n = ρ.length
      x = []
      y = []
      n.times do |i|
        x << ρ[i] * Math.cos(θ[i] * sign + offs)
        y << ρ[i] * Math.sin(θ[i] * sign + offs)
      end
      if hasline(mask)
        GR.setlinewidth(kvs[:linewidth] || 1)
        GR.polyline(x, y)
      end
      if hasmarker(mask)
        set_marker_style
        GR.polymarker(x, y)
      end
    end

    def plot_img(img)
      viewport = kvs[:vp].clone
      viewport[3] -= 0.05 if kvs.has_key?(:title)
      vp = kvs[:vp]

      if img.is_a?(String)
        width, height, data = GR.readimage(img)
        raise ArgumentError, "could not read image: #{img}" unless width.positive? && height.positive?
      else
        height, width = img.shape
        cmin, cmax = kvs[:crange]
        cmap = colormap
        data = img.flatten.to_a.map { |value| to_rgba(normalize_color(value, cmin, cmax), cmap) }
      end

      if width * (viewport[3] - viewport[2]) < height * (viewport[1] - viewport[0])
        w = width.to_f / height * (viewport[3] - viewport[2])
        xmin = [0.5 * (viewport[0] + viewport[1] - w), viewport[0]].max
        xmax = [0.5 * (viewport[0] + viewport[1] + w), viewport[1]].min
        ymin = viewport[2]
        ymax = viewport[3]
      else
        h = height.to_f / width * (viewport[1] - viewport[0])
        xmin = viewport[0]
        xmax = viewport[1]
        ymin = [0.5 * (viewport[3] + viewport[2] - h), viewport[2]].max
        ymax = [0.5 * (viewport[3] + viewport[2] + h), viewport[3]].min
      end

      GR.selntran(0)
      GR.setscale(0)
      if kvs[:xflip]
        tmp = xmax
        xmax = xmin
        xmin = tmp
      end
      if kvs[:yflip]
        tmp = ymax
        ymax = ymin
        ymin = tmp
      end
      GR.drawimage(xmin, xmax, ymin, ymax, width, height, data)

      if kvs.has_key?(:title)
        GR.savestate
        GR.settextalign(GR::TEXT_HALIGN_CENTER, GR::TEXT_VALIGN_TOP)
        text(0.5 * (viewport[0] + viewport[1]), vp[3], kvs[:title].to_s)
        GR.restorestate
      end
      GR.selntran(1)
    end

    def plot_iso(v)
      vmin, vmax = v.minmax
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

      max_uint = (2**16 - 1)
      values = Numo::UInt16.cast(((v - vmin) / (vmax - vmin) * max_uint).round)
      nx, ny, nz = v.shape
      level = ((isovalue - vmin) / (vmax - vmin) * max_uint).round
      rotation = ((kvs[:rotation] || 40) * Math::PI / 180.0)
      tilt = ((kvs[:tilt] || 60) * Math::PI / 180.0)
      r = 2.5
      require 'gr3'
      GR3.clear
      mesh = GR3.createisosurfacemesh(values, [2.0 / (nx - 1), 2.0 / (ny - 1), 2.0 / (nz - 1)],
                                      [-1, -1, -1],
                                      level)
      GR.selntran(0)
      begin
        color = kvs[:color] || [0.0, 0.5, 0.8]
        color = rgb(color) if color.is_a?(Integer)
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

    def colorbar(off = 0, colors = 256, range: kvs[:zrange])
      GR.savestate
      viewport = kvs[:viewport]
      log = kvs[:scale] & GR::OPTION_Z_LOG != 0
      zmin, zmax = axis_range(*range, nil, positive: log)
      options = log ? GR::OPTION_Y_LOG : 0
      options |= GR::OPTION_FLIP_Y if kvs[:zflip]
      GR.setscale(0)
      GR.setwindow(0, 1, zmin, zmax)
      GR.setscale(options)
      GR.setclipregion(GR::REGION_RECTANGLE)
      GR.setviewport(viewport[1] + 0.02 + off, viewport[1] + 0.05 + off,
                     viewport[2], viewport[3])
      l = linspace(0, 1, colors).map { |i| (1000 + i * 255).round }
      GR.setscale(options & ~GR::OPTION_Y_LOG)
      GR.cellarray(0, 1, zmin, zmax, 1, colors, l.reverse)
      GR.setscale(options)
      GR.setlinecolorind(1)
      diag = Math.sqrt((viewport[1] - viewport[0])**2 + (viewport[3] - viewport[2])**2)
      charheight = [0.016 * diag, 0.012].max
      GR.setcharheight(charheight)
      ztick = log ? 2 : auto_tick(zmin, zmax)
      y_axis = GR.axis('Y', position: 1, tick: ztick, org: zmin, major_count: 1, tick_size: 0.005)
      if GR.method(:drawaxis).arity == 1
        GR.drawaxis(y_axis)
      else
        GR.drawaxis('Y', y_axis)
      end
      GR.restorestate
    end

    def rgb(color)
      [
        ((color >> 16) & 0xff) / 255.0,
        ((color >> 8) & 0xff) / 255.0,
        (color & 0xff) / 255.0
      ]
    end

    def plot_data(figure = true)
      # GR.init

      # target = GR.displayname
      # if flag && target != None
      #   if target == "js" || target == "meta"
      #       send_meta(0)
      #   else
      #       send_serialized(target)
      #   end
      #   return
      # end

      kind = kvs[:kind] || :line
      GR.clearws if kvs[:clear]

      if scheme != 0
        8.times do |colorind|
          color = COLORS[scheme - 1][colorind]
          r, g, b = rgb(color)
          GR.setcolorrep(colorind, r, g, b)
          GR.setcolorrep(DISTINCT_CMAP[colorind], r, g, b) if scheme != 1
        end

        r, g, b = rgb(COLORS[scheme - 1][0])
        r2, g2, b2 = rgb(COLORS[scheme - 1][1])
        rdiff = r2 - r
        gdiff = g2 - g
        bdiff = b2 - b

        12.times do |colorind|
          f = colorind / 11.0
          GR.setcolorrep(91 - colorind, r + f * rdiff, g + f * gdiff, b + f * bdiff)
        end
      end

      if kvs.has_key?(:font)
        name = kvs[:font]
        # 'Cmuserif-Math' => :cmuserif_math
        sym_name = name.to_s.gsub('-', '_').downcase.to_sym
        if FONTS.include?(sym_name)
          font = FONTS[sym_name]
          GR.settextfontprec(font, font > 200 ? 3 : 0)
        else
          font = GR.loadfont(name)
          if font >= 0
            GR.settextfontprec(font, 3)
          else
            warn "Unknown font name: #{name}"
          end
        end
      else
        # The following fonts are the default in GR.jl
        # Japanese, Chinese, Korean, etc. cannot be displayed.

        # GR.settextfontprec(232, 3) # CM Serif Roman
      end

      set_viewport(kind, kvs[:subplot])
      if kvs[:ax] && kvs[:window]
        apply_window(kind)
      else
        set_window(kind)
      end
      unless kvs[:ax]
        if %i[polar polarhist].include?(kind)
          draw_polar_axes
        elsif !%i[imshow isosurface polarheatmap nonuniformpolarheatmap].include?(kind)
          draw_axes(kind)
        end
      end

      if kvs.has_key?(:colormap)
        GR.setcolormap(kvs[:colormap])
      else
        GR.setcolormap(GR::COLORMAP_VIRIDIS)
      end

      GR.uselinespec(' ')
      args.each do |x, y, z, c, spec|
        next if x&.empty? || y&.empty?

        spec ||= kvs[:spec] || ''
        GR.savestate
        GR.settransparency(kvs[:alpha]) if kvs.has_key?(:alpha)

        case kind

        when :line
          mask = GR.uselinespec(spec)
          if hasline(mask)
            linewidth = kvs[:linewidth] || 1
            GR.setlinewidth(linewidth)
            if c
              check_point_lengths(x, y, c)
              colors = color_indices(c).map do |index|
                GR.inqcolor(index.negative? ? GR.inqlinecolorind : index)
              end
              width = (100 * linewidth).round
              GR.gdp(x, y, GR::GDP_DRAW_LINES, colors.flat_map { |color| [width, color] })
            else
              GR.polyline(x, y)
            end
          end
          if hasmarker(mask)
            set_marker_style
            GR.polymarker(x, y)
          end

        when :step, :stairs
          mask = GR.uselinespec(spec)
          if hasline(mask)
            GR.setlinewidth(kvs[:linewidth] || 1)
            where = kvs[:where] || 'mid'
            n = x.length
            xs = [x[0]]
            case where
            when 'pre'
              ys = [y[0]]
              (n - 1).times do |i|
                xs << x[i]     << x[i + 1]
                ys << y[i + 1] << y[i + 1]
              end
            when 'post'
              ys = [y[0]]
              (n - 1).times do |i|
                xs << x[i + 1] << x[i + 1]
                ys << y[i]     << y[i + 1]
              end
            else
              ys = []
              (n - 1).times do |i|
                xs << 0.5 * (x[i] + x[i + 1]) << 0.5 * (x[i] + x[i + 1])
                ys << y[i] << y[i]
              end
              xs << x[n - 1]
              ys << y[n - 1] << y[n - 1]
            end
            GR.polyline(xs, ys)
          end
          if hasmarker(mask)
            set_marker_style
            GR.polymarker(x, y)
          end

        when :scatter
          GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
          GR.uselinespec(spec)
          set_marker_style
          if c
            check_point_lengths(x, y, z, c)
            color_indices(c).each_with_index do |index, i|
              next if index.negative?

              GR.setmarkercolorind(index)
              GR.setmarkersize(z[i]) if z
              GR.polymarker([x[i]], [y[i]])
            end
          else
            GR.polymarker(x, y, z)
          end

        when :stem
          check_point_lengths(x, y)
          baseline = stem_baseline
          GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
          GR.uselinespec(spec)
          set_marker_style
          GR.setlinewidth(kvs[:linewidth] || 1)
          x.to_a.zip(y.to_a).each do |xi, yi|
            GR.polyline([xi, xi], [baseline, yi])
            GR.polymarker([xi], [yi])
          end
          GR.setlinecolorind(1)
          GR.polyline(kvs[:window][0..1], [baseline, baseline])

        when :bar
          (0...x.length).step(2) do |i|
            GR.setfillcolorind(989)
            GR.setfillintstyle(GR::INTSTYLE_SOLID)
            GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
            GR.setfillcolorind(1)
            GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
            GR.fillrect(x[i], x[i + 1], y[i], y[i + 1])
          end

        when :hist
          horizontal = kvs[:horizontal]
          edges, counts = horizontal ? [y, x] : [x, y]
          baseline = kvs[:window][horizontal ? 0 : 2]
          counts.each_with_index do |count, i|
            bounds = [edges[i], edges[i + 1]]
            height = [baseline, count]
            rectangle = horizontal ? height + bounds : bounds + height
            GR.setfillcolorind(989)
            GR.setfillintstyle(GR::INTSTYLE_SOLID)
            GR.fillrect(*rectangle)
            GR.setfillcolorind(1)
            GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
            GR.fillrect(*rectangle)
          end

        when :polarhist
          ymin, ymax = kvs[:window][2..3]
          sign = (kvs[:theta_direction] || 1) > 0 ? 1 : -1
          offset = THETA_ZERO_LOCATION.fetch(kvs[:theta_zero_location] || 'E')
          angles = x.map { |value| (sign * value + offset) * 180 / Math::PI }
          y.each_with_index do |count, i|
            radius = (count - ymin) / (ymax - ymin).to_f
            next unless radius.positive?

            GR.setfillcolorind(989)
            GR.setfillintstyle(GR::INTSTYLE_SOLID)
            GR.fillarc(-radius, radius, -radius, radius, angles[i], angles[i + 1])
            GR.setfillcolorind(1)
            GR.setfillintstyle(GR::INTSTYLE_HOLLOW)
            GR.fillarc(-radius, radius, -radius, radius, angles[i], angles[i + 1])
          end
          draw_polar_axes(2)

        when :polarheatmap, :nonuniformpolarheatmap
          h, w = z.shape
          color_range = heatmap_color_range(z)
          z = z.reverse(1) if kvs[:xflip]
          z = z.reverse(0) if kvs[:yflip]
          colors = z.flatten.to_a.map { |value| heatmap_color_index(normalize_heatmap_color(value, color_range)) }
          sign = (kvs[:theta_direction] || 1) > 0 ? 1 : -1
          offset = THETA_ZERO_LOCATION.fetch(kvs[:theta_zero_location] || 'E')
          angles = x.map { |value| (sign * value + offset) * 180 / Math::PI }
          radii = y.map { |value| value / y.last.to_f }
          if kind == :polarheatmap && uniform_edges?(x) && uniform_edges?(y)
            GR.polarcellarray(0, 0, angles.first, angles.last, radii.first, radii.last, w, h, colors)
          else
            GR.nonuniformpolarcellarray(angles, radii, w, h, colors)
          end
          draw_polar_axes
          draw_polar_axes(2)
          colorbar(0.025, range: color_range)

        when :contour, :contourf
          zmin, zmax = kvs[:zrange]
          if scattered_grid_data?(x, y, z)
            x, y, z = GR.gridit(x, y, z, 200, 200)
            zmin, zmax = fix_minmax(*extrema(z))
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
          colorbar(0, h.length)

        when :hexbin
          nbins = kvs[:nbins] || 40
          cntmax = GR._hexbin_(x, y, nbins)
          if cntmax > 0
            kvs[:zrange] = [0, cntmax]
            colorbar
          end

        when :heatmap, :nonuniformheatmap
          h, w = z.shape
          cmap = colormap
          color_range = heatmap_color_range(z)
          levels = kvs[:levels] || 256
          levels = levels.length unless levels.is_a?(Integer)
          raise ArgumentError, 'heatmap levels must not be empty' unless levels.positive?

          data = z.flatten.to_a.map { |value| normalize_heatmap_color(value, color_range) }
          if kind == :heatmap && !ENV['GR_SCALE_FACTOR'] && uniform_edges?(x) && uniform_edges?(y)
            rgba = data.map { |v| to_rgba(v, cmap) }
            GR.drawimage(x.first, x.last, y.first, y.last, w, h, rgba)
          else
            colors = data.map { |value| heatmap_color_index(value) }
            GR.nonuniformcellarray(x, y, w, h, colors)
          end
          colorbar(0, levels, range: color_range)

        when :wireframe
          x, y, z = GR.gridit(x, y, z, 50, 50) if scattered_grid_data?(x, y, z)
          GR.setfillcolorind(0)
          GR._surface_(x, y, z, GR::OPTION_FILLED_MESH)
          draw_axes(kind, 2)

        when :surface
          x, y, z = GR.gridit(x, y, z, 200, 200) if scattered_grid_data?(x, y, z)
          if kvs[:accelerate] == false
            GR._surface_(x, y, z, GR::OPTION_COLORED_MESH)
          else
            require 'gr3'
            GR3.clear
            GR3.surface(x, y, z, GR::OPTION_COLORED_MESH)
          end
          draw_axes(kind, 2)
          colorbar(0.05)

        when :volume
          algorithm = kvs[:algorithm] || 0
          w, h, ratio = GR.inqvpsize
          GR.setpicturesizeforvolume((w * ratio).round, (h * ratio).round)
          require 'gr3'
          GR3.clear
          lighting = GR3.getlightparameters
          GR3.setlightparameters(0.8, 0.2, 0.1, 10.0)
          begin
            kvs[:crange] = GR3.volume(c, algorithm)
          ensure
            GR3.setlightparameters(*lighting)
          end
          draw_axes(kind, 2)
          colorbar(0.05, range: kvs[:crange])

        when :plot3
          mask = GR.uselinespec(spec)
          if hasline(mask)
            GR.setlinewidth(kvs[:linewidth] || 1)
            GR.polyline3d(x, y, z)
          end
          if hasmarker(mask)
            set_marker_style
            GR.polymarker3d(x, y, z)
          end
          draw_axes(kind, 2)

        when :scatter3
          GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
          GR.uselinespec(spec)
          set_marker_style
          if c
            check_point_lengths(x, y, z, c)
            color_indices(c).each_with_index do |index, i|
              next if index.negative?

              GR.setmarkercolorind(index)
              GR.polymarker3d([x[i]], [y[i]], [z[i]])
            end
          else
            GR.polymarker3d(x, y, z)
          end
          draw_axes(kind, 2)

        when :imshow
          plot_img(z)

        when :isosurface
          plot_iso(z)

        when :polar
          mask = GR.uselinespec(spec)
          plot_polar(x, y, mask)
          draw_polar_axes(2)

        when :trisurf
          GR.trisurface(x, y, z)
          draw_axes(kind, 2)
          colorbar(0.05)

        when :tricont
          zmin, zmax = kvs[:zrange]
          levels = linspace(zmin, zmax, 20)
          GR.tricontour(x, y, z, levels)
          colorbar

        when :shade
          xform = kvs[:xform] || 5
          if [x, y].any? { |values| values.respond_to?(:isnan) ? values.isnan.any? : values.any? { |v| v.is_a?(Float) && v.nan? } }
            GR.shadelines(x, y, xform: xform)
          else
            GR.shadepoints(x, y, xform: xform)
          end
        end

        GR.restorestate
      end

      draw_legend if %i[line step stairs scatter stem].include?(kind) && kvs[:labels] && !kvs[:labels].empty?

      GR.updatews if kvs[:update]
      return unless figure

      self.class.figure_plots.clear if kvs[:clear]
      self.class.figure_plots << self
      self.class.last_plot = self
    end

    def draw_legend
      w, h = legend_size
      viewport = kvs[:viewport]
      location = kvs[:location] || 1
      kind = kvs[:kind] || :line
      GR.savestate
      GR.selntran 0
      GR.setscale 0
      px = case location
           when 11, 12, 13
             viewport[1] + 0.11
           when 8, 9, 10
             0.5 * (viewport[0] + viewport[1] - w + 0.05)
           when 2, 3, 6
             viewport[0] + 0.11
           else
             viewport[1] - 0.05 - w
           end
      py = case location
           when 5, 6, 7, 10, 12
             0.5 * (viewport[2] + viewport[3] + h - 0.03)
           when 13
             viewport[2] + h
           when 3, 4, 8
             viewport[2] + h + 0.03
           when 11
             viewport[3] - 0.03
           else
             viewport[3] - 0.06
           end
      GR.setfillintstyle(GR::INTSTYLE_SOLID)
      GR.setfillcolorind(0)
      GR.fillrect(px - 0.08, px + w + 0.02, py + 0.03, py - h)
      GR.setlinetype(GR::LINETYPE_SOLID)
      GR.setlinecolorind(1)
      GR.setlinewidth(1)
      GR.drawrect(px - 0.08, px + w + 0.02, py + 0.03, py - h)
      GR.uselinespec(' ')
      args.zip(kvs[:labels]).first(kvs[:labels].length).each do |(_x, _y, _z, _c, spec), label|
        label = label.to_s
        _tbx, tby = inqtext(0, 0, label)
        dy = [(tby[2] - tby[0]) - 0.03, 0].max
        py -= 0.5 * dy

        GR.savestate
        if %i[scatter stem].include?(kind)
          GR.setmarkertype(GR::MARKERTYPE_SOLID_CIRCLE)
        end
        mask = GR.uselinespec(spec || kvs[:spec] || '')
        GR.polyline([px - 0.07, px - 0.01], [py, py]) if kind != :scatter && hasline(mask)
        if %i[scatter stem].include?(kind) || hasmarker(mask)
          GR.polymarker([px - 0.06, px - 0.02], [py, py])
        end
        GR.restorestate
        GR.settextalign(GR::TEXT_HALIGN_LEFT, GR::TEXT_VALIGN_HALF)
        text(px, py, label)
        py -= 0.5 * dy + 0.03
      end
      GR.selntran(1)
      GR.restorestate
    end

    def to_svg
      ## Need IRuby improvemend.
      GR.show(false) if ENV['GKS_WSTYPE'] == 'svg'
    end

    private

    def stem_baseline
      baseline = kvs[:baseline] || (kvs[:ylog] ? 1 : 0)
      unless baseline.finite? && (!kvs[:ylog] || baseline.positive?)
        raise ArgumentError, 'stem baseline must be finite and positive on a logarithmic axis'
      end

      baseline
    end

    def set_marker_style
      GR.setmarkersize(kvs[:markersize] || 1)
      GR.setborderwidth(kvs[:borderwidth] || 1)
    end

    def hasline(mask)
      mask == 0x00 || (mask & 0x01 != 0)
    end

    def hasmarker(mask)
      mask & 0x02 != 0
    end

    def colormap
      # rgb
      Array.new(256) do |colorind|
        color = GR.inqcolor(1000 + colorind)
        [(color & 0xff)         / 255.0,
         ((color >> 8)  & 0xff) / 255.0,
         ((color >> 16) & 0xff) / 255.0]
      end
    end

    def to_rgba(value, cmap)
      return 0 if value.nan?

      r, g, b = cmap[(value * 255).round]
      (255 << 24) + ((b * 255).round << 16) + ((g * 255).round << 8) + (r * 255).round
    end

    # https://gist.github.com/rysk-t/8d1aef0fb67abde1d259#gistcomment-1925021
    def linspace(low, high, num)
      return [low] if num == 1

      [*0..(num - 1)].collect { |i| low + i.to_f * (high - low) / (num - 1) }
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

    # Normalize a color c with the range [cmin, cmax]
    #   0 <= normalize_color(c, cmin, cmax) <= 1
    def check_point_lengths(*coordinates)
      GRCommons::GRCommonUtils.equal_length(*coordinates.compact)
    end

    def color_indices(values)
      cmin, cmax = kvs[:crange]
      values.map { |value| heatmap_color_index(normalize_color(value, cmin, cmax)) }
    end

    def heatmap_color_range(z)
      log = kvs[:scale] & GR::OPTION_Z_LOG != 0
      data_range = log ? extrema(z, positive: true) : kvs[:crange]
      min, max = data_range
      limits = kvs[:clim] if log
      axis_range(min, max, limits, positive: log)
    end

    def normalize_heatmap_color(value, range)
      if kvs[:scale] & GR::OPTION_Z_LOG != 0
        return Float::NAN unless value.finite? && value.positive?

        return normalize_color(Math.log10(value), *range.map { |limit| Math.log10(limit) })
      end

      normalize_color(value, *range)
    end

    def heatmap_color_index(value)
      value.nan? ? -1 : (1000 + value * 255).round
    end

    def uniform_edges?(edges)
      step = (edges.last - edges.first).to_f / (edges.length - 1)
      edges.each_cons(2).all? { |left, right| ((right - left) - step).abs <= step * 1e-6 }
    end

    def normalize_color(c, cmin, cmax)
      # NOTE: narray.map{|i| normalize_color(i)} There's room for speedup.
      return Float::NAN if c.nil? || !c.finite? || cmin > cmax

      c = c.clamp(cmin, cmax).to_f - cmin
      c /= (cmax - cmin) if cmin != cmax
      c
    end

    def inqtext(x, y, s)
      s = s.to_s
      if s.length >= 2 && s[0] == '$' && s[-1] == '$'
        GR.inqmathtex(x, y, s[1..-2])
      elsif s.include?('\\') || s.include?('_') || s.include?('^')
        GR.inqtextext(x, y, s)
      else
        GR.inqtext(x, y, s)
      end
    end

    def text(x, y, s)
      s = s.to_s
      if s.length >= 2 && s[0] == '$' && s[-1] == '$'
        GR.mathtex(x, y, s[1..-2])
      elsif s.include?('\\') || s.include?('_') || s.include?('^')
        GR.textext(x, y, s)
      else
        GR.text(x, y, s)
      end
    end

    def fix_minmax(a, b)
      if a == b
        padding = a.zero? ? 0.1 : a.abs * 0.1
        a -= padding
        b += padding
      end
      [a, b]
    end

    def axis_range(min, max, limits, positive:)
      min, max = positive ? [1.0, 10.0] : [0.0, 1.0] if min > max
      lower, upper = limits&.first, limits&.last
      min = lower if lower
      max = upper if upper
      unless min.finite? && max.finite? && (!positive || [min, max].all?(&:positive?))
        raise ArgumentError, 'axis limits must be finite and positive on a logarithmic axis'
      end
      if min > max && lower && upper
        raise ArgumentError, 'axis limits must be in increasing order'
      elsif min >= max && lower && !upper
        max = fix_minmax(min, min).last
      elsif min >= max && upper && !lower
        min = fix_minmax(max, max).first
      end
      fix_minmax(min, max)
    end

    def extrema(a, positive: false)
      amin = Float::INFINITY
      amax = -Float::INFINITY
      a.each do |el|
        next if el.nil? || !el.finite? || (positive && !el.positive?)

        amin = el if el < amin
        amax = el if el > amax
      end
      [amin, amax]
    end

    def minmax(kind)
      xmin = ymin = zmin = cmin = Float::INFINITY
      xmax = ymax = zmax = cmax = -Float::INFINITY
      scale = kvs[:scale] || 0
      args.each do |x, y, z, c|
        if x
          x0, x1 = extrema(x, positive: scale & GR::OPTION_X_LOG != 0)
          xmin = [x0, xmin].min
          xmax = [x1, xmax].max
        elsif %i[volume isosurface].include?(kind)
          xmin = -1
          xmax = 1
        else
          xmin = 0
          xmax = 1
        end
        if y
          y0, y1 = extrema(y, positive: scale & GR::OPTION_Y_LOG != 0)
          ymin = [y0, ymin].min
          ymax = [y1, ymax].max
        elsif %i[volume isosurface].include?(kind)
          ymin = -1
          ymax = 1
        else
          ymin = 0
          ymax = 1
        end
        z = nil if kind == :imshow && z.is_a?(String)
        if z
          z0, z1 = extrema(z, positive: scale & GR::OPTION_Z_LOG != 0)
          zmin = [z0, zmin].min
          zmax = [z1, zmax].max
        elsif %i[volume isosurface].include?(kind)
          zmin = -1
          zmax = 1
        else
          zmin = 0
          zmax = 1
        end
        if c
          c0, c1 = extrema(c)
          cmin = [c0, cmin].min
          cmax = [c1, cmax].max
        elsif z
          c0, c1 = extrema(z)
          cmin = [c0, cmin].min
          cmax = [c1, cmax].max
        end
      end
      if kind == :stem
        baseline = stem_baseline
        ymin = [ymin, baseline].min
        ymax = [ymax, baseline].max
      end
      xmin, xmax = axis_range(xmin, xmax, kvs[:xlim], positive: scale & GR::OPTION_X_LOG != 0)
      ymin, ymax = axis_range(ymin, ymax, kvs[:ylim], positive: scale & GR::OPTION_Y_LOG != 0)
      zmin, zmax = axis_range(zmin, zmax, kvs[:zlim], positive: scale & GR::OPTION_Z_LOG != 0)

      # kvs[:xlim], kvs[:ylim], kvs[:zlim] is supposed to be Array or Range
      kvs[:xrange] = [xmin, xmax]
      kvs[:yrange] = [ymin, ymax]
      kvs[:zrange] = [zmin, zmax]

      limits = kvs[:clim]
      kvs[:crange] = [limits&.first || cmin, limits&.last || cmax]
    end

    def to_wc(wn)
      xmin, ymin = GR.ndctowc(wn[0], wn[2])
      xmax, ymax = GR.ndctowc(wn[1], wn[3])
      [xmin, xmax, ymin, ymax]
    end

    def auto_tick(amin, amax)
      scale = 10.0**Math.log10(amax - amin).truncate
      tick_size = [5.0, 2.0, 1.0, 0.5, 0.2, 0.1, 0.05, 0.02, 0.01]
      tick = 1.0
      tick_size.each_with_index do |tsize, i|
        n = ((amax - amin) / scale / tsize).truncate
        if n > 7
          tick = tick_size[i - 1]
          break
        end
      end
      tick * scale
    end

    def legend_size
      scale = GR.inqscale
      GR.selntran(0)
      GR.setscale(0)
      w = 0
      h = 0
      kvs[:labels].each do |label|
        label = label.to_s
        tbx, tby = inqtext(0, 0, label)
        w = [w, tbx[2] - tbx[0]].max
        h += [tby[2] - tby[0], 0.03].max
      end
      GR.setscale(scale)
      GR.selntran(1)
      [w, h]
    end

    def scattered_grid_data?(x, y, z)
      (!narray?(z) || z.ndim == 1) && x.length == z.length && y.length == z.length
    end

    def narray?(data)
      GRCommons::GRCommonUtils.narray?(data)
    end
  end

  class << self
    # (Plot) Draw one or more line plots.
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

    # (Plot) Draw a heatmap.
    def heatmap(*args)
      cartesian_heatmap(:heatmap, *args)
    end

    # (Plot) Draw a nonuniformheatmap.
    def nonuniformheatmap(*args)
      cartesian_heatmap(:nonuniformheatmap, *args)
    end

    # (Plot) Draw a polarheatmap.
    def polarheatmap(*args)
      polar_heatmap(:polarheatmap, *args)
    end

    # (Plot) Draw a nonuniformpolarheatmap.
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

    # (Plot) Draw a triangular contour plot.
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

    # (Plot)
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

    # (Plot)
    def volume(v, kv = {})
      v = Numo::DFloat.cast(v)
      unless v.ndim == 3 && !v.empty? && v.isfinite.all?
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
          plt.kvs[:yticklabels] = labels.map(&:to_s)
        else
          plt.args = [[wc, hc, nil, nil, '']]
          plt.kvs[:xticks] = [1, 1]
          plt.kvs[:xticklabels] = labels.map(&:to_s)
        end
      end
    end

    # (Plot) Draw a histogram.
    def histogram(series, kv = {})
      edges, counts = hist(series, kv[:nbins] || 0)
      create_plot(:hist, kv) do |plt|
        x, y = kv[:horizontal] ? [counts, edges] : [edges, counts]
        plt.args = [[x, y, nil, nil, '']]
      end
    end

    # (Plot) Draw an image.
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

    # (Plot) Draw an isosurface.
    def isosurface(v, kv = {})
      v = Numo::DFloat.cast(v)
      unless v.ndim == 3 && v.shape.all? { |length| length >= 2 } && v.isfinite.all?
        raise ArgumentError, 'isosurface data must be a finite three-dimensional grid with at least two samples per axis'
      end
      if kv[:isovalue] && !kv[:isovalue].finite?
        raise ArgumentError, 'isovalue must be finite'
      end

      create_plot(:isosurface, kv) do |plt|
        plt.args = [[nil, nil, v, nil, '']]
      end
    end

    def hold(flag = true)
      plt = GR::Plot.last_plot
      return { ax: false, clear: true } unless flag && plt&.kvs&.[](:window)

      plt.kvs.slice(:window, :viewport, :subplot, :size, :figsize, :dpi, :scale,
                    :xaxis, :yaxis, :zaxis, :zrange, :crange, :rotation, :tilt).merge(ax: true, clear: false)
    end

    # Set current subplot index.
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

    # (Plot) Save the current figure to a file.
    def savefig(filename, kv = {})
      last_plot = GR::Plot.last_plot
      raise ArgumentError, 'no figure has been drawn' unless last_plot

      plots = GR::Plot.figure_plots
      plots = [last_plot] unless plots.last.equal?(last_plot)
      GR.beginprint(filename)
      begin
        plots.each do |plot|
          copy = plot.dup
          options = plot.kvs.dup
          if options.delete(:panzoom)
            options[:xlim] = options[:window][0..1]
            options[:ylim] = options[:window][2..3]
          end
          options.merge!(kv) if plot.equal?(last_plot)
          copy.kvs = options
          copy.plot_data(false)
        end
      ensure
        GR.endprint
      end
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
        height, width = z.shape
        x = (1..width).to_a
        y = (1..height).to_a
      when 3
        x, y, z = args
        z = plot_matrix(z)
        height, width = z.shape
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
        height, width = z.shape
        angles = (0..width).map { |i| i.to_f / width * 2 * Math::PI }
        radii = (0..height).map { |i| i.to_f / height }
      when 3
        angles, radii, z = args
        z = plot_matrix(z)
        height, width = z.shape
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
          height, width = z.shape
          x = (1..width).to_a
          y = (1..height).to_a
        else
          x, y, z = values
          z = plot_matrix(z) if rectangular_rows?(z)
        end

        if z.respond_to?(:call)
          z = plot_matrix(y.to_a.map { |yi| x.to_a.map { |xi| z.call(xi, yi) } })
        end

        if narray?(z) && z.ndim == 2
          unless z.shape == [y.length, x.length]
            raise ArgumentError, 'grid shape must match the y and x coordinate lengths'
          end
          if triangular
            x, y = [x.to_a * y.length, y.to_a.flat_map { |value| Array.new(x.length, value) }]
            z = z.flatten
          end
        elsif !x || !y || !z ||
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
      if rectangular_rows?(data)
        width = data.first.length
        raise ArgumentError, 'matrix rows must have the same length' unless data.all? { |row| row.length == width }

        data = Numo::DFloat.cast(data)
      end
      return data if narray?(data) && data.ndim == 2 && !data.empty?

      raise ArgumentError, 'expected a nonempty two-dimensional matrix'
    end

    def hist(x, nbins = 0)
      GR::Plot::Histogram.hist(x, nbins)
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
