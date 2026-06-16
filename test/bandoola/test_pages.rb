require "test_helper"

module Bandoola
  class TestPages < Minitest::Test
    # A body taller than one page, with a header and a numbered footer.
    class Report < Bandoola::View
      def header
        text(class: "text-sm") { "Report" }
      end

      def footer
        text(class: "text-sm") { "Page #{page_number} of #{page_count}" }
      end

      def view_template
        40.times { |i| div(class: "p-2 mb-2 border-1") { text { "Row #{i + 1}" } } }
      end
    end

    class OnePager < Bandoola::View
      def header = text { "Header" }
      def footer = text { "Footer" }
      def view_template = text { "Just a line" }
    end

    def page_count(contents)
      contents[%r{/Count (\d+)}, 1].to_i
    end

    def test_tall_body_splits_into_multiple_pages
      view = Report.new
      view.render

      assert_operator page_count(view.contents), :>, 1
      # One Page object and one content stream per page.
      assert_equal page_count(view.contents), view.contents.scan("/Type /Page ").length
    end

    def test_body_content_is_split_not_duplicated
      view = Report.new
      view.render

      # Every row appears exactly once across all the pages.
      counts = (1..40).map { |i| view.contents.scan("(Row #{i}) Tj").length }
      assert_equal [1], counts.uniq
    end

    def test_header_and_footer_repeat_on_every_page
      view = Report.new
      view.render
      pages = page_count(view.contents)

      assert_equal pages, view.contents.scan("(Report) Tj").length
      # The footer's page number differs per page.
      assert_includes view.contents, "(Page 1 of #{pages}) Tj"
      assert_includes view.contents, "(Page #{pages} of #{pages}) Tj"
    end

    def test_shared_resources_and_mediabox_live_once_on_the_pages_node
      view = Report.new
      view.render

      assert_equal 1, view.contents.scan("/MediaBox").length
      assert_equal 1, view.contents.scan("/Type /Pages").length
    end

    def test_short_document_with_header_footer_is_one_page
      view = OnePager.new
      view.render

      assert_equal 1, page_count(view.contents)
      assert_includes view.contents, "(Header) Tj"
      assert_includes view.contents, "(Footer) Tj"
    end

    class Plain < Bandoola::View
      def header = text { "Head" }
      def footer = text { "Foot" }
      def view_template = text { "Body" }
    end

    class Spaced < Bandoola::View
      # 8 * 4 = 32pt of air below
      def header = div(class: "mb-8") { text { "Head" } }
      def footer = text { "Foot" }
      def view_template = text { "Body" }
    end

    def body_top(view)
      view.render
      view.contents[/([\d.]+) ([\d.]+) Td\n\(Body\)/, 2].to_f
    end

    def test_header_bottom_margin_pushes_the_body_down
      assert_in_delta 32.0, body_top(Plain.new) - body_top(Spaced.new), 0.01
    end

    # Items whose margins matter: without counting the my-8 margins, six items
    # (height ~28 each) would fit one 360pt-tall body; with them (~92 each) only
    # three fit, so the document must be two pages. Catches body overflowing the
    # page (and onto a footer).
    class Margined < Bandoola::View
      def height = 400
      def margin = 20

      def view_template
        6.times { |i| div(class: "my-8 border-1") { text { "X#{i}" } } }
      end
    end

    def test_pagination_counts_element_margins
      view = Margined.new
      view.render

      assert_equal 2, page_count(view.contents)
    end

    def test_a_view_without_header_or_footer_still_renders
      klass = Class.new(Bandoola::View) do
        def view_template = text { "no chrome" }
      end
      contents = klass.new.render

      assert_equal 1, page_count(contents)
      assert_includes contents, "(no chrome) Tj"
    end
  end
end
