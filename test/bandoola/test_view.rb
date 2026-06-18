require "test_helper"
require "tempfile"

module Bandoola
  class TestView < Minitest::Test
    class HelloView < Bandoola::View
      def view_template
        text(class: "foo") do
          "Hello World!"
        end
      end
    end

    class MultiLineView < Bandoola::View
      def view_template
        text { "first line" }
        text { "second line" }
      end
    end

    class NestedView < Bandoola::View
      def view_template
        div(class: "foo border-1") do
          text(class: "bar") do
            "Hello world!"
          end
          div(class: "baz border-1") do
            text { "Wheee" }
          end
        end
      end
    end

    class EscapingView < Bandoola::View
      def view_template
        text { "a (b) \\c" }
      end
    end

    def test_render_populates_contents_with_pdf_bytes
      view = HelloView.new
      view.render

      assert view.contents.start_with?("%PDF-1.4")
      assert_includes view.contents, "(Hello World!) Tj"
    end

    def test_render_returns_the_contents
      view = HelloView.new
      result = view.render

      assert_equal view.contents, result
    end

    def test_write_persists_the_rendered_contents
      Tempfile.create(["foo", ".pdf"]) do |file|
        view = HelloView.new
        view.render
        view.write(file.path)

        assert_equal view.contents, File.binread(file.path)
      end
    end

    def test_multiple_text_elements_render_as_separate_lines
      view = MultiLineView.new
      view.render

      assert_includes view.contents, "(first line) Tj"
      assert_includes view.contents, "(second line) Tj"
    end

    def test_nested_div_and_text_render_into_one_buffer
      view = NestedView.new
      view.render

      # Both text elements and both div rectangles end up in the same content
      # stream, in source order.
      assert_includes view.contents, "(Hello world!) Tj"
      assert_includes view.contents, "(Wheee) Tj"
      assert_equal 2, view.contents.scan("re\nS").length
    end

    def test_special_characters_are_escaped
      view = EscapingView.new
      view.render

      assert_includes view.contents, "(a \\(b\\) \\\\c) Tj"
    end

    class BorderlessView < Bandoola::View
      def view_template
        div { text { "no box" } }
      end
    end

    class BorderedView < Bandoola::View
      def view_template
        div(class: "border-4") { text { "boxed" } }
      end
    end

    def test_div_has_no_border_by_default
      view = BorderlessView.new
      view.render

      refute_includes view.contents, " re\n"
    end

    def test_border_class_strokes_with_its_line_width
      view = BorderedView.new
      view.render

      assert_includes view.contents, "4 w\n" # line width of border-4
      assert_includes view.contents, "re\nS\n"
    end

    class BottomBorderView < Bandoola::View
      def view_template
        div(class: "border-b-2") { text { "underlined box" } }
      end
    end

    def test_per_side_border_strokes_only_that_edge
      view = BottomBorderView.new
      view.render

      assert_includes view.contents, "2 w\n"   # border-b-2 width
      assert_includes view.contents, " l\nS\n" # a single stroked line segment
      refute_includes view.contents, "re\nS\n" # not a whole-box rectangle stroke
    end

    class RoundedView < Bandoola::View
      def view_template
        div(class: "bg-cyan-300 rounded-lg p-4") { text { "rounded fill" } }
      end
    end

    def test_rounded_div_draws_curved_corners_instead_of_a_rectangle
      view = RoundedView.new
      view.render

      # Four Bézier corners, no plain rectangle — and it fills (bg) with no
      # border, answering "does rounding work without a border?".
      assert_equal 4, view.contents.scan(" c\n").length
      refute_includes view.contents, " re\n"
      assert_includes view.contents, "f\n"
    end

    def test_view_template_must_be_implemented
      assert_raises(NotImplementedError) { Bandoola::View.new.render }
    end

    def test_default_page_geometry
      view = HelloView.new
      view.render

      assert_includes view.contents, "/MediaBox [0 0 794 1123]" # A4 at 96 DPI
    end

    class CustomPageView < Bandoola::View
      def width = 400
      def height = 1000
      def margin = 10

      def view_template
        div(class: "border-1") { text { "custom page" } }
      end
    end

    def test_overridden_geometry_changes_mediabox_and_layout
      view = CustomPageView.new
      view.render

      assert_includes view.contents, "/MediaBox [0 0 400 1000]"
      # The root box starts at the (overridden) margin and spans width - 2*margin.
      assert_includes view.contents, "10 " # left edge at margin 10
      assert_includes view.contents, "380 " # box width = 400 - 20
    end
  end
end
