require "test_helper"

module Bandoola
  class TestWrapping < Minitest::Test
    Style = Bandoola::View::Style
    PARAGRAPH = "The quick brown fox jumps over the lazy dog and then keeps " \
                "running across the meadow toward the distant hills.".freeze

    def lines_in(contents)
      contents.scan(/\([^)]*\) Tj/).length # one Tj per laid-out line (standard font)
    end

    class Narrow < Bandoola::View
      def view_template = div(class: "w-1/4") { text { PARAGRAPH } }
    end

    class Wide < Bandoola::View
      def view_template = div(class: "w-full") { text { PARAGRAPH } }
    end

    def test_text_wraps_to_the_box_width
      narrow = lines_in(Narrow.new.render)
      wide = lines_in(Wide.new.render)

      assert_operator narrow, :>, wide          # a quarter-width box needs more lines
      assert_operator narrow, :>, 1             # and definitely more than one
    end

    def test_explicit_newlines_still_break
      view = Class.new(Bandoola::View) do
        def view_template = div(class: "w-full") { text { "one\ntwo\nthree" } }
      end.new
      view.render

      assert_includes view.contents, "(one) Tj"
      assert_includes view.contents, "(two) Tj"
      assert_includes view.contents, "(three) Tj"
    end

    class TallBox < Bandoola::View
      def view_template = div(class: "w-1/4 border-1") { text { PARAGRAPH } }
    end

    def test_box_grows_to_fit_the_wrapped_lines
      view = TallBox.new
      view.render
      # The bordered box's height (4th number of its `re S`) spans several lines.
      height = view.contents[/[\d.]+ [\d.]+ [\d.]+ ([\d.]+) re/, 1].to_f

      assert_operator height, :>, 2 * 28 # taller than two default line-heights
    end

    def test_a_word_wider_than_the_box_gets_its_own_line
      view = Class.new(Bandoola::View) do
        def view_template = div(class: "w-1/4") { text { "supercalifragilisticexpialidocious word" } }
      end.new

      view.render # must not raise; the long word overflows on its own line
      assert_includes view.contents, "(supercalifragilisticexpialidocious) Tj"
    end

    def test_text_alignment_shifts_the_line
      x_of = lambda do |align|
        view = Class.new(Bandoola::View) do
          define_method(:view_template) { div(class: "w-full") { text(class: "text-#{align}") { "Hi" } } }
        end.new
        view.render[/([\d.]+) [\d.]+ Td\n\(Hi\)/, 1].to_f
      end

      left = x_of.call("left")
      center = x_of.call("center")
      right = x_of.call("right")

      assert_in_delta 96.0, left, 0.5     # left edge = margin
      assert_operator center, :>, left    # centered sits further right
      assert_operator right, :>, center   # right-aligned further still
    end

    def test_alignment_and_color_share_the_text_prefix
      style = Style.parse("text-center text-rose-500")

      assert_equal :center, style.text_align
      refute_nil style.text_color
    end

    def test_standard_font_width_metrics
      helvetica = Bandoola::StandardFont.new("Helvetica")
      courier = Bandoola::StandardFont.new("Courier")

      # "iiii" is much narrower than "MMMM" in a proportional font, equal in mono.
      assert_operator helvetica.width_of("iiii", 24), :<, helvetica.width_of("MMMM", 24)
      assert_in_delta courier.width_of("iiii", 24), courier.width_of("MMMM", 24), 0.001
    end
  end
end
