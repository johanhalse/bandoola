module Bandoola
  class View
    class Style
      # Padding and margin: the p-* and m-* classes (p-4, px-2, mt-1, …). Both
      # use the shared spacing SCALE and the same side letters, so they live
      # together. Mixed into Style.
      module Spacing
        SPACING = /\A([mp])([trblxy]?)-(\d+)\z/

        # Which edges each side letter touches (empty = all four, Tailwind's
        # x/y axes, or a single t/r/b/l edge).
        SIDES = {
          "" => %i[top right bottom left],
          "x" => %i[left right],
          "y" => %i[top bottom],
          "t" => %i[top],
          "r" => %i[right],
          "b" => %i[bottom],
          "l" => %i[left]
        }.freeze

        attr_reader :margin, :padding

        def init_spacing
          @margin = Inset.new(0, 0, 0, 0)
          @padding = Inset.new(0, 0, 0, 0)
        end

        def apply_spacing_token(token)
          match = token.match(SPACING)
          return unless match

          points = SCALE[match[3].to_i]
          return unless points # steps outside Tailwind's scale have no effect

          inset = match[1] == "m" ? @margin : @padding
          SIDES.fetch(match[2]).each { |edge| inset[edge] = points }
        end
      end
    end
  end
end
