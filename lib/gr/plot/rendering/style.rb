# frozen_string_literal: true

module GR
  class Plot
    module Rendering
      class Style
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

        COLORS = [
          [0xffffff, 0x000000, 0xff0000, 0x00ff00, 0x0000ff, 0x00ffff, 0xffff00, 0xff00ff],
          [0x282c34, 0xd7dae0, 0xcb4e42, 0x99c27c, 0x85a9fc, 0x5ab6c1, 0xd09a6a, 0xc57bdb],
          [0xfdf6e3, 0x657b83, 0xdc322f, 0x859900, 0x268bd2, 0x2aa198, 0xb58900, 0xd33682],
          [0x002b36, 0x839496, 0xdc322f, 0x859900, 0x268bd2, 0x2aa198, 0xb58900, 0xd33682]
        ].freeze

        DISTINCT_CMAP = [0, 1, 984, 987, 989, 983, 994, 988].freeze

        def initialize(options, scheme)
          @kvs = options
          @scheme = scheme
        end

        def apply
          if scheme != 0
            8.times do |colorind|
              color = COLORS[scheme - 1][colorind]
              r, g, b = self.class.rgb(color)
              GR.setcolorrep(colorind, r, g, b)
              GR.setcolorrep(DISTINCT_CMAP[colorind], r, g, b) if scheme != 1
            end

            r, g, b = self.class.rgb(COLORS[scheme - 1][0])
            r2, g2, b2 = self.class.rgb(COLORS[scheme - 1][1])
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
          end
        end

        def apply_colormap
          if kvs.has_key?(:colormap)
            GR.setcolormap(kvs[:colormap])
          else
            GR.setcolormap(GR::COLORMAP_VIRIDIS)
          end
        end

        def self.rgb(color)
          [
            ((color >> 16) & 0xff) / 255.0,
            ((color >> 8) & 0xff) / 255.0,
            (color & 0xff) / 255.0
          ]
        end

        private

        attr_reader :kvs, :scheme
      end
    end
  end
end
