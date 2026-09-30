module Bandoola
  class View
    class Style
      # Typography classes:
      #   font-sans / font-serif / font-mono / font-<name>  -> font family
      #   font-light/normal/medium/semibold/bold/...        -> font weight
      #   text-xs … text-9xl                                -> font size (pt)
      #   underline / no-underline                          -> text decoration
      #   leading-none/tight/…/loose, leading-3 … leading-10 -> line height
      #
      # The family is recorded by name (the View resolves it to an actual font
      # at render time). The weight is a number; since we don't carry separate
      # weight files, the renderer synthesises heavier weights with a stroke
      # ("faux bold"), so anything below normal renders like normal. A name
      # that is a known weight keyword can't double as a family name.
      #
      # text- also covers font size (text-xs … text-9xl) and alignment
      # (text-left/center/right). These share the prefix with colors
      # (text-cyan-500); each handler recognises only its own keywords, so they
      # never claim each other's tokens.
      # Mixed into Style.
      module Typography
        FONT = /\Afont-([a-z0-9-]+)\z/

        WEIGHTS = {
          "thin" => 100, "extralight" => 200, "light" => 300, "normal" => 400,
          "medium" => 500, "semibold" => 600, "bold" => 700, "extrabold" => 800,
          "black" => 900
        }.freeze

        # Tailwind's font-size scale, in points (1px ≈ 1pt).
        SIZES = {
          "xs" => 12, "sm" => 14, "base" => 16, "lg" => 18, "xl" => 20,
          "2xl" => 24, "3xl" => 30, "4xl" => 36, "5xl" => 48, "6xl" => 60,
          "7xl" => 72, "8xl" => 96, "9xl" => 128
        }.freeze

        ALIGNMENTS = %w[left center right].freeze

        # Tailwind's relative line heights, as multiples of the font size.
        # leading-<n> is instead a fixed height on the spacing scale.
        LEADINGS = {
          "none" => 1.0, "tight" => 1.25, "snug" => 1.375, "normal" => 1.5,
          "relaxed" => 1.625, "loose" => 2.0
        }.freeze

        # +leading+ is [:ratio, multiple] or [:fixed, points], or nil.
        attr_reader :font, :font_weight, :text_size, :text_align, :underline, :leading

        def init_typography
          @font = nil
          @font_weight = nil
          @text_size = nil
          @text_align = nil
          @underline = false
          @leading = nil
        end

        def apply_leading_token(token)
          return unless token.start_with?("leading-")

          key = token.delete_prefix("leading-")
          if (ratio = LEADINGS[key])
            @leading = [:ratio, ratio]
          elsif key.match?(/\A\d+\z/) && (points = SCALE[key.to_i])
            @leading = [:fixed, points]
          end
        end

        def apply_decoration_token(token)
          case token
          when "underline" then @underline = true
          when "no-underline" then @underline = false
          end
        end

        def apply_font_token(token)
          match = token.match(FONT)
          return unless match

          name = match[1]
          if WEIGHTS.key?(name)
            @font_weight = WEIGHTS[name]
          else
            @font = name
          end
        end

        def apply_text_token(token)
          return unless token.start_with?("text-")

          key = token.delete_prefix("text-")
          if (size = SIZES[key])
            @text_size = size
          elsif ALIGNMENTS.include?(key)
            @text_align = key.to_sym
          end
        end
      end
    end
  end
end
