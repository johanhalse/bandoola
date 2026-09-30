require "test_helper"

module Bandoola
  class TestLeading < Minitest::Test
    Style = Bandoola::View::Style
    TOP = 1123 - 96 # the body's top edge

    # Baselines (y of each Td) of the standard-font text runs, top to bottom.
    def baselines(contents)
      contents.scan(/[\d.]+ ([\d.]+) Td\n\(/).flatten.map(&:to_f)
    end

    def render(&)
      view = Class.new(Bandoola::View) { define_method(:view_template, &) }.new
      view.render
      view.contents
    end

    def test_leading_classes_parse
      assert_equal [:ratio, 1.0], Style.parse("leading-none").leading
      assert_equal [:ratio, 1.25], Style.parse("leading-tight").leading
      assert_equal [:ratio, 1.375], Style.parse("leading-snug").leading
      assert_equal [:ratio, 1.5], Style.parse("leading-normal").leading
      assert_equal [:ratio, 1.625], Style.parse("leading-relaxed").leading
      assert_equal [:ratio, 2.0], Style.parse("leading-loose").leading
      assert_equal [:fixed, 24], Style.parse("leading-6").leading
      assert_equal [:fixed, 40], Style.parse("leading-10").leading
      assert_nil Style.parse("leading-13").leading # off Tailwind's scale
      assert_nil Style.parse("leading-bogus").leading
      assert_nil Style.parse("").leading
    end

    def test_default_line_height_is_unchanged
      first, second = baselines(render { text { "a\nb" } })

      assert_in_delta 28, first - second, 0.01
    end

    def test_relative_leading_scales_with_the_font_size
      first, second = baselines(render { text(class: "leading-loose") { "a\nb" } })
      small_first, small_second = baselines(render { text(class: "leading-loose text-sm") { "a\nb" } })

      assert_in_delta 48, first - second, 0.01
      assert_in_delta 28, small_first - small_second, 0.01
    end

    def test_fixed_leading_ignores_the_font_size
      first, second = baselines(render { text(class: "leading-6 text-4xl") { "a\nb" } })

      assert_in_delta 24, first - second, 0.01
    end

    def test_extra_space_is_split_above_and_below_the_text
      first, = baselines(render { text(class: "leading-loose") { "a" } })

      assert_in_delta TOP - 12 - 24, first, 0.01 # half of the 24pt extra sits above
    end

    def test_leading_sets_the_box_height
      contents = render { div(class: "border-1") { text(class: "leading-loose") { "a\nb" } } }
      height = contents[/[\d.]+ [\d.]+ [\d.]+ ([\d.]+) re/, 1].to_f

      assert_in_delta 96, height, 0.01
    end

    def test_leading_is_inherited_from_a_div
      first, second = baselines(render { div(class: "leading-loose") { text(class: "text-sm") { "a\nb" } } })

      assert_in_delta 28, first - second, 0.01 # the ratio, applied to the text's own size
    end

    def test_own_leading_wins_over_the_inherited_one
      first, second = baselines(render { div(class: "leading-loose") { text(class: "leading-none") { "a\nb" } } })

      assert_in_delta 24, first - second, 0.01
    end

    def test_spans_use_leading
      first, second = baselines(render do
        div(class: "leading-loose") do
          span { "one\n" }
          span { "two" }
        end
      end)

      assert_in_delta 48, first - second, 0.01
      assert_in_delta TOP - 12 - 24, first, 0.01
    end

    def test_a_span_line_fits_every_span_half_leading
      contents = render do
        div do
          span(class: "text-sm leading-10") { "small " } # 40pt line: 13pt above and below
          span(class: "leading-none") { "big" } # 24pt line, no extra
        end
        text(class: "leading-none") { "below" }
      end
      small, big, below = baselines(contents)

      assert_equal small, big
      assert_in_delta TOP - 27, big, 0.01 # the small span's box reaches highest (13 + 14 > 24)
      assert_in_delta TOP - 27 - 13 - 24, below, 0.01 # line = 27 above + 13 below the baseline
    end
  end
end
