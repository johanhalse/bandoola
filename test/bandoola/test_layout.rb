require "test_helper"

module Bandoola
  class TestLayout < Minitest::Test
    Style = Bandoola::View::Style

    # --- class parsing -------------------------------------------------------

    def test_p_applies_to_all_sides
      style = Style.parse("p-8")

      assert_equal 32, style.padding.top
      assert_equal 32, style.padding.right
      assert_equal 32, style.padding.bottom
      assert_equal 32, style.padding.left
    end

    def test_axis_and_single_side_spacing
      style = Style.parse("px-2 py-4 mt-1 ml-3")

      assert_equal 8, style.padding.left
      assert_equal 8, style.padding.right
      assert_equal 16, style.padding.top
      assert_equal 16, style.padding.bottom
      assert_equal 4, style.margin.top
      assert_equal 12, style.margin.left
    end

    def test_axis_margins
      x = Style.parse("mx-4").margin
      y = Style.parse("my-4").margin

      assert_equal [0, 16, 0, 16], [x.top, x.right, x.bottom, x.left] # mx -> left/right
      assert_equal [16, 0, 16, 0], [y.top, y.right, y.bottom, y.left] # my -> top/bottom
    end

    def test_width_fractions_up_to_sevenths
      assert_equal [1, 2], Style.parse("w-1/2").width_fraction
      assert_equal [3, 5], Style.parse("w-3/5").width_fraction
      assert_equal [6, 7], Style.parse("w-6/7").width_fraction
    end

    def test_fixed_widths_and_heights_use_the_spacing_scale
      assert_equal 8, Style.parse("w-2").width      # 2 * 4
      assert_equal 256, Style.parse("w-64").width   # 64 * 4
      assert_equal 4, Style.parse("h-1").height
      assert_equal 64, Style.parse("h-16").height
    end

    def test_steps_outside_the_tailwind_scale_have_no_effect
      assert_nil Style.parse("w-31").width # 31 is not a Tailwind step
      assert_equal 0, Style.parse("p-13").padding.top
      assert_equal 48, Style.parse("p-12").padding.top # but 12 is
    end

    def test_border_radius_scale
      assert_nil Style.parse("").radius
      assert_equal 0, Style.parse("rounded-none").radius
      assert_equal 4, Style.parse("rounded").radius
      assert_equal 6, Style.parse("rounded-md").radius
      assert_equal 24, Style.parse("rounded-3xl").radius
      assert_operator Style.parse("rounded-full").radius, :>, 1000
    end

    def test_border_widths_up_to_sixteen
      assert_nil Style.parse("").border
      assert_equal({ top: 1, right: 1, bottom: 1, left: 1 }, Style.parse("border-1").border)
      assert_equal({ top: 2, right: 2, bottom: 2, left: 2 }, Style.parse("border-2").border)
      assert_equal({ top: 16, right: 16, bottom: 16, left: 16 }, Style.parse("border-16").border)
      assert_nil Style.parse("border-17").border # out of range, ignored
    end

    def test_bare_border_means_one_point_on_every_side
      assert_equal({ top: 1, right: 1, bottom: 1, left: 1 }, Style.parse("border").border)
    end

    def test_per_side_border_classes
      assert_equal({ top: 0, right: 0, bottom: 1, left: 0 }, Style.parse("border-b").border)
      assert_equal({ top: 4, right: 0, bottom: 0, left: 0 }, Style.parse("border-t-4").border)
      assert_equal({ top: 0, right: 1, bottom: 0, left: 1 }, Style.parse("border-x").border)
      assert_equal({ top: 2, right: 0, bottom: 2, left: 0 }, Style.parse("border-y-2").border)
    end

    def test_per_side_classes_combine
      assert_equal({ top: 1, right: 0, bottom: 2, left: 0 }, Style.parse("border-t border-b-2").border)
    end

    def test_per_side_border_does_not_swallow_border_color
      style = Style.parse("border-b border-red-500")
      assert_equal 1, style.border[:bottom]
      refute_nil style.border_color
    end

    def test_height_fractions
      assert_equal [1, 2], Style.parse("h-1/2").height_fraction
      assert_equal [3, 4], Style.parse("h-3/4").height_fraction
      assert_equal [1, 1], Style.parse("h-full").height_fraction # full height = fill the parent
    end

    def test_w_full_and_no_class_mean_full_width
      assert_nil Style.parse("w-full").width_fraction
      assert_nil Style.parse("").width_fraction
      assert_nil Style.parse(nil).width_fraction
    end

    def test_class_accepts_a_string_or_an_array
      from_string = Style.parse("px-2 w-1/2")
      from_array = Style.parse(["px-2", "w-1/2"])

      assert_equal from_string.padding.left, from_array.padding.left
      assert_equal from_string.width_fraction, from_array.width_fraction
    end

    def test_unknown_classes_are_ignored
      style = Style.parse("foo bar")

      assert_equal 0, style.padding.top
      assert_nil style.width_fraction
    end

    # --- flow / reflow -------------------------------------------------------

    class TwoHalves < Bandoola::View
      def view_template
        div(class: "w-1/2 border-1") { text { "L" } }
        div(class: "w-1/2 border-1") { text { "R" } }
      end
    end

    class TwoBlocks < Bandoola::View
      def view_template
        div(class: "border-1") { text { "A" } }
        div(class: "border-1") { text { "B" } }
      end
    end

    def rectangles(contents)
      contents.scan(/^(-?[\d.]+) (-?[\d.]+) (-?[\d.]+) (-?[\d.]+) re$/)
              .map { |row| row.map(&:to_f) }
    end

    def test_half_width_blocks_share_a_row
      view = TwoHalves.new
      view.render

      left, right = rectangles(view.contents)

      assert_in_delta left[1], right[1], 0.01 # same bottom edge => same row
      assert_operator right[0], :>, left[0]   # second sits to the right
    end

    def test_full_width_blocks_stack_with_no_gap
      view = TwoBlocks.new
      view.render

      first, second = rectangles(view.contents)

      assert_in_delta first[0], second[0], 0.01      # same left edge
      assert_operator second[1], :<, first[1]        # second is lower down
      # No default margin: the second block's top meets the first block's bottom.
      assert_in_delta first[1], second[1] + second[3], 0.01
    end
  end
end
