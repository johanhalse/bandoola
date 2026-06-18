module Bandoola
  class View
    class Style
      # Border widths and corner radius. `border` and `border-N` (border-1 …
      # border-16) set a stroke width in points on every side; the directional
      # classes set a subset — -t/-r/-b/-l one edge, -x left+right, -y
      # top+bottom — each optionally with a width (`border-b-2`) and defaulting
      # to 1pt. The rounded-* classes set a corner radius, also in points
      # (Tailwind's scale, 1px ≈ 1pt). Border color lives in Colors;
      # border-<color>-<shade> has a word between the dashes, so it never
      # collides with these. Mixed into Style.
      module Borders
        # border / border-2 / border-b / border-t-4 / border-x-2.
        BORDER = /\Aborder(?:-([xytrbl]))?(?:-(\d+))?\z/
        WIDTHS = (1..16)

        # Which edges each directional suffix paints (nil = bare/numeric form).
        SIDES = {
          nil => %i[top right bottom left],
          "t" => %i[top], "r" => %i[right], "b" => %i[bottom], "l" => %i[left],
          "x" => %i[left right], "y" => %i[top bottom]
        }.freeze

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
          @border = nil # {top:, right:, bottom:, left:} widths in points, or nil
          @radius = nil # corner radius in points, or nil for square corners
        end

        def apply_border_token(token)
          if (match = token.match(BORDER))
            apply_border_width(match[1], match[2])
          elsif RADII.key?(token)
            @radius = RADII[token]
          end
        end

        # Set +width+ (defaulting to 1pt) on the edges named by +side+, lazily
        # allocating the per-side hash so a div with no border classes keeps a
        # nil border.
        def apply_border_width(side, width)
          width = width ? width.to_i : 1
          return unless WIDTHS.include?(width)

          @border ||= { top: 0, right: 0, bottom: 0, left: 0 }
          SIDES.fetch(side).each { |edge| @border[edge] = width }
        end
      end
    end
  end
end
