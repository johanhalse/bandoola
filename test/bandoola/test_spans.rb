require "test_helper"

module Bandoola
  class TestSpans < Minitest::Test
    # [x, baseline, text] for every standard-font text run in the content stream.
    def runs(contents)
      contents.scan(/([\d.]+) ([\d.]+) Td\n\(([^)]*)\) Tj/).map { |x, y, text| [x.to_f, y.to_f, text] }
    end

    class InlineView < Bandoola::View
      def view_template
        div(class: "mb-2") do
          span { "This is " }
          span(class: "font-bold") { "cool " }
          span { "as heck" }
        end
      end
    end

    def test_spans_share_one_line
      view = InlineView.new
      view.render
      pieces = runs(view.contents)

      assert_equal ["This is", "cool", "as heck"], pieces.map(&:last)
      assert_equal 1, pieces.map { |_, y, _| y }.uniq.size # one shared baseline
      xs = pieces.map(&:first)

      assert_equal xs.sort, xs # left to right
      assert_in_delta 96.0, xs.first, 0.01 # starts at the margin
    end

    def test_each_span_uses_its_own_weight
      view = InlineView.new
      view.render

      assert_match(%r{/F2 24 Tf\n[\d.]+ [\d.]+ Td\n\(cool\) Tj}, view.contents)
      assert_includes view.contents, "/BaseFont /Helvetica-Bold"
      assert_includes view.contents, "/BaseFont /Helvetica /Encoding"
    end

    def test_following_span_starts_after_the_previous_one_plus_a_space
      view = InlineView.new
      view.render
      first, second, = runs(view.contents)
      font = StandardFont.new("Helvetica")
      expected = 96 + font.width_of("This is", 24) + font.width_of(" ", 24)

      assert_in_delta expected, second[0], 0.01
      assert_operator second[0], :>, first[0]
    end

    class WrappingView < Bandoola::View
      def view_template
        div(class: "w-1/4") do
          span { "The quick brown fox " }
          span(class: "font-bold") { "jumps over the lazy dog " }
          span { "and keeps on running" }
        end
      end
    end

    def test_spans_wrap_across_lines
      view = WrappingView.new
      view.render
      pieces = runs(view.contents)

      assert_operator pieces.map { |_, y, _| y }.uniq.size, :>, 2
      assert_equal "The quick brown fox jumps over the lazy dog and keeps on running",
                   pieces.map(&:last).join(" ")
    end

    class WeightedDivView < Bandoola::View
      def view_template
        div(class: "font-bold") { span { "inherited" } }
      end
    end

    def test_spans_inherit_the_div_weight
      view = WeightedDivView.new
      view.render

      assert_includes view.contents, "/BaseFont /Helvetica-Bold"
    end

    class ColoredView < Bandoola::View
      def view_template
        div do
          span { "plain " }
          span(class: "text-rose-500") { "rose" }
        end
      end
    end

    def test_span_text_color
      view = ColoredView.new
      view.render

      assert_match(/q\n[\d.]+ [\d.]+ [\d.]+ rg\nBT\n[^\n]+\n[^\n]+\n\(rose\) Tj\nET\nQ/, view.contents)
    end

    class MixedSizeView < Bandoola::View
      def view_template
        div do
          span(class: "text-sm") { "small " }
          span(class: "text-4xl") { "big" }
        end
        text { "below" }
      end
    end

    def test_line_height_fits_the_largest_span
      view = MixedSizeView.new
      view.render
      small, big, below = runs(view.contents)

      top = 1123 - 96
      assert_equal small[1], big[1] # a shared baseline
      assert_in_delta top - 3 - 36, big[1], 0.01 # set by the tallest span (plus its half-leading)
      assert_in_delta top - 42 - 2 - 24, below[1], 0.01 # the line took the big span's height
    end

    class InterruptedView < Bandoola::View
      def view_template
        div do
          span { "one" }
          text { "two" }
          span { "three" }
        end
      end
    end

    def test_a_block_element_breaks_the_inline_run
      view = InterruptedView.new
      view.render

      assert_equal 3, runs(view.contents).map { |_, y, _| y }.uniq.size
    end

    class NewlineView < Bandoola::View
      def view_template
        div do
          span { "one\n" }
          span { "two" }
        end
      end
    end

    def test_newlines_in_spans_break_the_line
      view = NewlineView.new
      view.render

      assert_equal 2, runs(view.contents).map { |_, y, _| y }.uniq.size
    end

    class PagedView < Bandoola::View
      def view_template
        30.times { |i| div(class: "mb-2") { span { "row #{i}" } } }
      end
    end

    def test_span_runs_paginate
      view = PagedView.new
      view.render

      assert_includes view.contents, "/Count 2"
      assert_includes view.contents, "(row 29) Tj"
    end
  end
end
