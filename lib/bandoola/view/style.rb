require_relative "style/spacing"
require_relative "style/borders"
require_relative "style/colors"
require_relative "style/typography"

module Bandoola
  class View
    # A box's spacing on each edge, in PDF points.
    Inset = Struct.new(:top, :right, :bottom, :left)

    # The visual style parsed from an element's `class` keyword. The vocabulary
    # borrows from Tailwind. This file keeps the shared scale and the sizing
    # classes; the other concerns live in mixins beside it:
    #
    #   Spacing  p-4 px-2 mt-1            padding / margin   (style/spacing.rb)
    #   Borders  border-2                 border width       (style/borders.rb)
    #   Colors   bg-cyan-100 border-...   colors            (style/colors.rb)
    #
    # Sizing (kept here):
    #   w-2 w-64 h-8             fixed width / height (the shared SCALE)
    #   w-1/2 w-6/7 h-3/4        fractional width / height
    #   w-full h-full           fill the container
    #
    # Spacing and fixed sizes share one scale: `n` maps to `n * SPACING_UNIT`
    # points. The allowed steps are Tailwind's — close together at the low end
    # and increasingly sparse higher up (…12, 14, 16, 20, 24…), so `p-6` and
    # `w-64` are valid but `w-31` is not. Unknown classes are ignored, so
    # decorative names can sit alongside layout ones with no effect yet.
    class Style
      SPACING_UNIT = 4

      # Tailwind's spacing scale (the integer steps): dense low, sparse high.
      SCALE = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 16, 20, 24, 28,
               32, 36, 40, 44, 48, 52, 56, 60, 64].to_h { |step| [step, step * SPACING_UNIT] }.freeze

      SIZE_FRACTION = %r{\A([wh])-(\d+)/(\d+)\z}
      SIZE_FIXED = /\A([wh])-(\d+)\z/

      include Spacing
      include Borders
      include Colors
      include Typography

      attr_reader :width, :width_fraction, :height, :height_fraction

      def self.none
        new
      end

      # Parse a `class` value into a Style. Accepts a String (split on
      # whitespace), an Array of tokens, or nil.
      def self.parse(value)
        new.apply(tokens(value))
      end

      # Normalize a `class` value to an array of tokens: a String is split on
      # whitespace, an Array is flattened (its entries normalized in turn),
      # and nil yields none.
      def self.tokens(value)
        case value
        when Array then value.flat_map { |item| tokens(item) }
        when String then value.split(/\s+/).reject(&:empty?)
        when nil then []
        else [value.to_s]
        end
      end

      def initialize
        init_spacing
        init_sizing
        init_borders
        init_colors
        init_typography
      end

      def apply(tokens)
        tokens.each { |token| apply_token(token) }
        self
      end

      private

      # Try each concern in turn. A token matches at most one, so the others
      # simply do nothing — no branching, no precedence to reason about.
      def apply_token(token)
        apply_spacing_token(token)
        apply_sizing_token(token)
        apply_border_token(token)
        apply_color_token(token)
        apply_font_token(token)
        apply_text_token(token)
        apply_decoration_token(token)
        apply_leading_token(token)
      end

      def init_sizing
        @width = nil           # fixed width in points, or nil
        @width_fraction = nil  # [numerator, denominator], or nil
        @height = nil
        @height_fraction = nil
      end

      def apply_sizing_token(token)
        if (match = token.match(SIZE_FRACTION))
          apply_fraction(match[1], [match[2].to_i, match[3].to_i])
        elsif (match = token.match(SIZE_FIXED))
          apply_fixed(match[1], SCALE[match[2].to_i])
        elsif token == "w-full"
          # Width already defaults to full, so "full" just clears any size.
          @width = @width_fraction = nil
        elsif token == "h-full"
          # Height defaults to auto, so "full" means fill the available height.
          @height = nil
          @height_fraction = [1, 1]
        end
      end

      def apply_fraction(axis, fraction)
        if axis == "w"
          @width = nil
          @width_fraction = fraction
        else
          @height = nil
          @height_fraction = fraction
        end
      end

      def apply_fixed(axis, points)
        return unless points # steps outside Tailwind's scale have no effect

        if axis == "w"
          @width = points
          @width_fraction = nil
        else
          @height = points
          @height_fraction = nil
        end
      end
    end
  end
end
