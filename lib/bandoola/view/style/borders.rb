module Bandoola
  class View
    class Style
      # Border width and corner radius. border-N (border-1 … border-16) is a
      # stroke width in points; the rounded-* classes set a corner radius, also
      # in points (Tailwind's scale, 1px ≈ 1pt). Border color lives in Colors;
      # border-<color>-<shade> has a word between the dashes, so it never
      # collides with border-N. Mixed into Style.
      module Borders
        BORDER = /\Aborder-(\d+)\z/
        WIDTHS = (1..16)

        # Tailwind's border-radius scale, in points. rounded-full uses a large
        # value the renderer clamps to half the box (a pill / circle).
        RADII = {
          "rounded-none" => 0,
          "rounded-sm" => 2,
          "rounded" => 4,
          "rounded-md" => 6,
          "rounded-lg" => 8,
          "rounded-xl" => 12,
          "rounded-2xl" => 16,
          "rounded-3xl" => 24,
          "rounded-full" => 9999
        }.freeze

        attr_reader :border, :radius

        def init_borders
          @border = nil # stroke width in points, or nil for no border
          @radius = nil # corner radius in points, or nil for square corners
        end

        def apply_border_token(token)
          if (match = token.match(BORDER))
            width = match[1].to_i
            @border = width if WIDTHS.include?(width)
          elsif RADII.key?(token)
            @radius = RADII[token]
          end
        end
      end
    end
  end
end
