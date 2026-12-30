# GR::Plot

[![Gem Version](https://badge.fury.io/rb/gr-plot.svg)](https://badge.fury.io/rb/gr-plot)
[![Lines of Code](https://img.shields.io/endpoint?url=https%3A%2F%2Ftokei.kojix2.net%2Fbadge%2Fgithub%2Fred-data-tools%2Fgr-plot%2Flines)](https://tokei.kojix2.net/github/red-data-tools/gr-plot)

A simple, matlab-style API for [GR.rb](https://github.com/red-data-tools/GR.rb)

* GR::Plot follows the high-level plotting interface in [GR.jl's jlgr](https://github.com/jheinen/GR.jl/blob/master/GR/src/jlgr.jl).
* This module was originally part of GR.rb. GR::Plot has been separated from GR.rb to make GR.rb easier to maintain.

## Installation

Install the native GR libraries first. See the [GR installation guide](https://github.com/red-data-tools/GR.rb#gr-installation).

```sh
gem install gr-plot
```

With `ruby-gr` 0.73.30.0 or later, you can plot Ruby arrays without installing
Numo. To use Numo arrays, install either `numo-narray` or `numo-narray-alt`
and load it with `require 'numo/narray'`.

## Usage

```ruby
require 'gr/plot'

x = [0, 1, 2, 3]
GR.plot(x, [0, 1, 4, 9], title: 'Squares', xlabel: 'x', ylabel: 'x squared')
GR.savefig('squares.png')
```

Use `GKS_WSTYPE=100 ruby plot.rb` to run this without opening a plot window.

Pass the options returned by `GR.subplot` to each plotting call to lay out
several panels. `GR.savefig` exports the entire figure.

```ruby
require 'gr/plot'

GR.plot([1, 3, 2], GR.subplot(1, 2, 1, title: 'Line plot'))
GR.heatmap([[1, 2, 3], [4, 5, 6]], GR.subplot(1, 2, 2, title: 'Heatmap'))
GR.savefig('panels.svg')
```

* [Plotting API reference](https://red-data-tools.github.io/gr-plot/GR.html)
* [More examples in GR.rb](https://github.com/red-data-tools/GR.rb/tree/main/examples)
* [Plotting examples on the wiki](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions)

## Architecture

Following GR.jl's `jlgr` and GRUtils, the public `GR` plotting methods normalize
arguments and manage the current figure. They build a `GR::Plot::Rendering::Figure`
for display or export. The figure manages the GR workstation and draws each
`PlotObject` in order.

Each `PlotObject` composes a viewport, axes, geometries, legend, and colorbar.
A geometry owns one series and draws it using the panel's coordinates and
styles. It can return color limits for the panel's colorbar. The renderer
can also draw explicit figures loaded through `gr/plot/rendering`.

## Contributing

* Pull requests are welcome.
* Please post [issues to GR.rb](https://github.com/red-data-tools/GR.rb/issues).
