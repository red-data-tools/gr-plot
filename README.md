# GR::Plot

[![Gem Version](https://badge.fury.io/rb/gr-plot.svg)](https://badge.fury.io/rb/gr-plot)
[![Lines of Code](https://img.shields.io/endpoint?url=https%3A%2F%2Ftokei.kojix2.net%2Fbadge%2Fgithub%2Fred-data-tools%2Fgr-plot%2Flines)](https://tokei.kojix2.net/github/red-data-tools/gr-plot)

A simple, matlab-style API for [GR.rb](https://github.com/red-data-tools/GR.rb)

* GR::Plot follows the high-level plotting interface in [GR.jl's jlgr](https://github.com/jheinen/GR.jl/blob/master/GR/src/jlgr.jl).
* This module was originally part of GR.rb. GR::Plot has been separated from GR.rb to make GR.rb easier to maintain.

## Installation

```
gem install gr-plot
```

Ruby arrays work without a Numo gem when using a version of `ruby-gr` with
optional Numo support. To use Numo arrays, declare either `numo-narray` or
`numo-narray-alt` in your application and load it with `require 'numo/narray'`.

## Usage

* [wiki](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions)
* [doc](https://red-data-tools.github.io/gr-plot/)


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
