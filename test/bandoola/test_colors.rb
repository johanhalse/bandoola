require "test_helper"

module Bandoola
  class TestColors < Minitest::Test
    Style = Bandoola::View::Style

    def test_palette_has_every_family_and_shade
      palette = Style::Colors::PALETTE

      assert_equal 22, palette.size
      assert(palette.values.all? { |shades| shades.keys == [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950] })
      assert_equal "#06b6d4", palette.dig("cyan", 500)
    end

    def test_bg_class_sets_a_background_color
      style = Style.parse("bg-cyan-100")

      # #cffafe => 207, 250, 254 over 255
      assert_in_delta 207 / 255.0, style.background[0], 0.0001
      assert_in_delta 250 / 255.0, style.background[1], 0.0001
      assert_in_delta 254 / 255.0, style.background[2], 0.0001
    end

    def test_border_color_class_sets_a_border_color
      style = Style.parse("border-rose-500")

      refute_nil style.border_color
      assert_nil style.border # color alone does not set a width
    end

    def test_border_width_and_border_color_do_not_collide
      style = Style.parse("border-2 border-rose-500")

      assert_equal({ top: 2, right: 2, bottom: 2, left: 2 }, style.border)
      refute_nil style.border_color
    end

    def test_unknown_colors_are_ignored
      assert_nil Style.parse("bg-cyan-999").background
      assert_nil Style.parse("bg-mauve-100").background
    end

    def test_black_and_white
      assert_equal [0.0, 0.0, 0.0], Style.parse("bg-black").background
      assert_equal [1.0, 1.0, 1.0], Style.parse("bg-white").background
      assert_equal [0.0, 0.0, 0.0], Style.parse("border-black").border_color
    end

    def test_bare_color_defaults_to_its_base_shade
      bare = Style.parse("bg-cyan").background
      explicit = Style.parse("bg-cyan-500").background

      assert_equal explicit, bare
    end

    def test_text_color_class
      assert_equal [1.0, 1.0, 1.0], Style.parse("text-white").text_color
      refute_nil Style.parse("text-rose-500").text_color
      assert_equal Style.parse("text-cyan-500").text_color, Style.parse("text-cyan").text_color
    end

    class FilledView < Bandoola::View
      def view_template
        div(class: "bg-sky-200 border-2 border-blue-600 p-4") { text { "boxed" } }
      end
    end

    class WhiteTextView < Bandoola::View
      def view_template
        div(class: "bg-slate-800 p-4") { text(class: "text-white") { "light" } }
      end
    end

    def test_text_is_filled_with_its_color
      view = WhiteTextView.new
      view.render

      # white fill (1 1 1 rg) is set around the text, then restored.
      assert_includes view.contents, "1 1 1 rg\n"
      assert_includes view.contents, "(light) Tj"
    end

    def test_text_without_a_color_class_sets_no_fill
      view = FilledView.new
      view.render

      # the bg fill uses rg, but the text itself adds no extra color op
      assert_equal 1, view.contents.scan(" rg\n").length
    end

    def test_div_fills_background_and_strokes_colored_border
      view = FilledView.new
      view.render

      assert_includes view.contents, " rg\n" # background fill color
      assert_includes view.contents, "re\nf\n" # filled rectangle
      assert_includes view.contents, " RG\n" # stroke color
      assert_includes view.contents, "2 w\n" # border width
    end
  end
end
