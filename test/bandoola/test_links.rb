require "test_helper"

module Bandoola
  class TestLinks < Minitest::Test
    Style = Bandoola::View::Style
    HELVETICA = StandardFont.new("Helvetica")

    # The four numbers of every link annotation's /Rect.
    def link_rects(contents)
      contents.scan(%r{/Subtype /Link /Rect \[([\d. ]+)\]}).map { |(rect)| rect.split.map(&:to_f) }
    end

    class LinkView < Bandoola::View
      def view_template
        a(class: "underline text-blue-800", href: "https://www.example.com") { "Foo" }
      end
    end

    def test_a_makes_a_uri_link_annotation
      view = LinkView.new
      view.render

      assert_includes view.contents, "/Annots ["
      assert_includes view.contents, "/S /URI /URI (https://www.example.com)"
      assert_equal 1, link_rects(view.contents).size
    end

    def test_link_rect_covers_the_text
      view = LinkView.new
      view.render
      left, bottom, right, top = link_rects(view.contents).first
      baseline = view.contents[/([\d.]+) Td\n\(Foo\) Tj/, 1].to_f

      assert_in_delta 96.0, left, 0.01
      assert_in_delta 96.0 + HELVETICA.width_of("Foo", 24), right, 0.01
      assert_operator bottom, :<, baseline
      assert_operator top, :>, baseline
    end

    def test_a_draws_its_text_in_the_given_color
      view = LinkView.new
      view.render

      assert_match(/0\.118 0\.251 0\.686 rg\nBT\n[^\n]+\n[^\n]+\n\(Foo\) Tj/, view.contents)
    end

    class InlineLinkView < Bandoola::View
      def view_template
        div do
          span { "Visit " }
          a(href: "https://www.example.com") { "here" }
          span { " today" }
        end
      end
    end

    def test_a_flows_inline_with_spans
      view = InlineLinkView.new
      view.render
      baselines = view.contents.scan(/[\d.]+ ([\d.]+) Td\n\(/).flatten.uniq
      left, = link_rects(view.contents).first

      assert_equal 1, baselines.size
      assert_in_delta 96.0 + HELVETICA.width_of("Visit", 24) + HELVETICA.width_of(" ", 24), left, 0.01
    end

    class WrappedLinkView < Bandoola::View
      def view_template
        div(class: "w-1/4") { a(href: "https://example.com") { "a link long enough to wrap onto several lines" } }
      end
    end

    def test_a_wrapped_link_gets_a_rect_per_line
      view = WrappedLinkView.new
      view.render

      assert_operator link_rects(view.contents).size, :>, 1
    end

    class PagedLinkView < Bandoola::View
      def view_template
        30.times { |i| div(class: "mb-2") { text { "row #{i}" } } }
        a(href: "https://example.com/last") { "last" }
      end
    end

    def test_links_land_on_the_page_that_draws_them
      view = PagedLinkView.new
      view.render
      pages = view.contents.scan(%r{<< /Type /Page /Parent[^\n]*>>})

      assert_equal 2, pages.size
      refute_includes pages.first, "/Annots"
      assert_includes pages.last, "/Annots"
    end

    class EscapedLinkView < Bandoola::View
      def view_template
        a(href: "https://example.com/a_(b)\\c") { "odd" }
      end
    end

    def test_uri_is_escaped
      view = EscapedLinkView.new
      view.render

      assert_includes view.contents, "/URI (https://example.com/a_\\(b\\)\\\\c)"
    end

    def test_underline_class
      assert Style.parse("underline").underline
      refute Style.parse("underline no-underline").underline
      refute Style.parse("").underline
    end

    def test_underline_is_a_rule_in_the_text_color
      view = LinkView.new
      view.render

      assert_match(/q\n0\.118 0\.251 0\.686 rg\n[\d. ]+ re\nf\nQ/, view.contents)
    end

    class UnderlinedTextView < Bandoola::View
      def view_template
        text(class: "underline") { "plain text" }
        div { span(class: "underline") { "a span" } }
      end
    end

    def test_text_and_span_can_be_underlined
      view = UnderlinedTextView.new
      view.render

      assert_equal 2, view.contents.scan("re\nf\nQ").size
      refute_includes view.contents, "/Annots" # underline alone isn't a link
    end

    class PlainLinkView < Bandoola::View
      def view_template
        a(href: "https://example.com") { "no decoration" }
      end
    end

    def test_links_are_not_underlined_by_default
      view = PlainLinkView.new
      view.render

      refute_match(/re\nf/, view.contents)
    end
  end
end
