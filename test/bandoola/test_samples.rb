require "test_helper"
require "fileutils"

module Bandoola
  # These tests double as a way to eyeball what the renderer produces: each one
  # writes a PDF into tmp/pdf_samples/ (gitignored) and sanity-checks it. Open
  # the files in that directory to inspect the output.
  class TestSamples < Minitest::Test
    OUTPUT_DIR = File.expand_path("../../tmp/pdf_samples", __dir__)

    # A plain paragraph of text, no boxes.
    class HelloSample < Bandoola::View
      def view_template
        text { "Hello World!" }
        text { "bandoola renders this with no dependencies." }
      end
    end

    # Nested boxes that show how padding insets each level.
    class PaddingSample < Bandoola::View
      def view_template
        div(class: "p-8 border-1") do
          text { "Outer box, p-8" }
          div(class: "p-4 border-1") do
            text { "Inner box, p-4" }
          end
        end
      end
    end

    # Fractional widths flowing into rows, like a simple grid. The first row
    # holds three thirds; the next two blocks are too wide to share a row, so
    # the second reflows underneath.
    class GridSample < Bandoola::View
      def view_template
        div(class: "p-4 border-1") do
          div(class: "w-1/3 p-2 border-1") { text { "1/3" } }
          div(class: "w-1/3 p-2 border-1") { text { "1/3" } }
          div(class: "w-1/3 p-2 border-1") { text { "1/3" } }

          div(class: "w-2/3 p-2 border-1") { text { "2/3" } }
          div(class: "w-1/2 p-2 border-1") { text { "1/2 (wraps)" } }
        end
      end
    end

    # Margins between blocks and a column narrower than the page.
    class MarginSample < Bandoola::View
      def view_template
        div(class: "w-3/4") do
          div(class: "p-4 mb-4 border-1") { text { "First, mb-4 below" } }
          div(class: "p-4 mb-4 border-1") { text { "Second, mb-4 below" } }
          div(class: "p-4 border-1") { text { "Third" } }
        end
      end
    end

    # Boxes whose height comes from h- classes rather than their content: two
    # fixed heights and one fraction of the page. Each holds a single line of
    # text, so the extra height below the text shows the class taking effect.
    class HeightSample < Bandoola::View
      def view_template
        div(class: "p-4 border-1") do
          text { "h- heights (box taller than its text):" }
          div(class: "h-16 p-2 mb-4 border-1") { text { "h-16 — 64pt tall" } }
          div(class: "h-32 p-2 mb-4 border-1") { text { "h-32 — 128pt tall" } }
          div(class: "h-1/2 p-2 border-1") { text { "h-1/2 — half the page" } }
        end
      end
    end

    # Background fills and colored borders from the Tailwind palette.
    class ColorSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          text { "Tailwind background and border colors:" }
          div(class: "bg-cyan-100 border-2 border-cyan-600 p-4 mb-2") { text { "bg-cyan-100" } }
          div(class: "bg-rose-100 border-2 border-rose-600 p-4 mb-2") { text { "bg-rose-100" } }
          div(class: "bg-emerald-200 border-2 border-emerald-700 p-4 mb-2") { text { "bg-emerald-200" } }
          div(class: "bg-white border-2 border-black p-4 mb-2") { text { "bg-white, border-black" } }
          div(class: "bg-slate-800 p-4") { text(class: "text-white") { "bg-slate-800, text-white" } }
        end
      end
    end

    # The same box drawn with increasing border widths.
    class BorderSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          text { "Border widths 1, 2, 4, 8, 16:" }
          [1, 2, 4, 8, 16].each do |width|
            div(class: "p-2 mb-2 border-#{width}") { text { "border-#{width}" } }
          end
        end
      end
    end

    # An SVG logo rendered at three fixed widths, each boxed.
    class LogoSample < Bandoola::View
      LOGO = File.expand_path("../fixtures/bankid.svg", __dir__)

      def view_template
        div(class: "p-4 border-1") do
          text { "BankID logo, w-16 / w-32 / w-64" }
          div(class: "p-2 border-1") { img(src: LOGO, class: "w-16") }
          div(class: "p-2 border-1") { img(src: LOGO, class: "w-32") }
          div(class: "p-2 border-1") { img(src: LOGO, class: "w-64") }
        end
      end
    end

    # An embedded JPEG photo at two widths.
    class PhotoSample < Bandoola::View
      PHOTO = File.expand_path("../fixtures/sven-bender.jpg", __dir__)

      def view_template
        div(class: "p-4 border-1") do
          text { "Embedded JPEG: square, rounded-2xl, and a circle" }
          div(class: "border-1") { img(src: PHOTO, class: "w-32") }
          img(src: PHOTO, class: "w-32 rounded-2xl")
          img(src: PHOTO, class: "w-32 rounded-full")
        end
      end
    end

    # Rounded corners at a few radii, with and without borders.
    class RoundedSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          text { "Rounded corners (rounded-sm/md/lg/2xl/full):" }
          div(class: "bg-cyan-200 border-2 border-cyan-700 rounded-md p-4 mb-2") { text { "rounded-md, boxed" } }
          div(class: "bg-rose-200 rounded-2xl p-4 mb-2") { text { "rounded-2xl, fill only (no border)" } }
          div(class: "border-2 border-slate-700 rounded-full p-4 mb-2") { text { "rounded-full, border only" } }
          div(class: "bg-emerald-300 rounded-sm p-4") { text { "rounded-sm" } }
        end
      end
    end

    # The three built-in font families plus embedded TrueType fonts (an upright
    # and an italic), used directly and inherited from a div.
    class FontSample < Bandoola::View
      register_font :roboto, File.expand_path("../fixtures/roboto.ttf", __dir__)
      register_font :"roboto-italic", File.expand_path("../fixtures/roboto-italic.ttf", __dir__)

      def view_template
        div(class: "p-4") do
          text(class: "font-sans") { "font-sans (Helvetica): Lorem ipsum" }
          text(class: "font-serif") { "font-serif (Times): Lorem ipsum" }
          text(class: "font-mono") { "font-mono (Courier): Lorem ipsum" }
          text(class: "font-roboto") { "font-roboto (embedded): Lorem ipsum" }
          text(class: "font-roboto-italic") { "font-roboto-italic (embedded): Lorem ipsum" }
          div(class: "font-roboto mt-2") do
            text { "inherited from the div: Lorem ipsum" }
          end
          text(class: "font-roboto mt-2") { "Swedish: Räksmörgås på Åland (åäöÅÄÖ)" }
        end
      end
    end

    # The font-weight classes. The standard fonts have only regular and bold
    # faces, so weights below normal render as normal and the rest are the
    # nearest face plus faux bold.
    class WeightSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          %w[thin extralight light normal medium semibold bold extrabold black].each do |weight|
            text(class: "font-#{weight}") { "font-#{weight}: The quick brown fox" }
          end
          div(class: "font-bold mt-2") do
            text { "bold inherited from the div" }
          end
        end
      end
    end

    # Inline spans mixing weights, sizes and colors within one wrapped paragraph.
    class SpanSample < Bandoola::View
      def view_template
        div(class: "p-4 w-1/2 border-1") do
          span { "This is " }
          span(class: "font-bold") { "cool " }
          span { "as heck, and it " }
          span(class: "text-rose-500 font-semibold") { "wraps across spans " }
          span(class: "text-4xl") { "big " }
          span(class: "text-sm") { "and small alike." }
        end
      end
    end

    # Clickable links: a standalone one and one inline in a sentence.
    class LinkSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          a(class: "underline text-blue-800", href: "https://www.example.com") { "Foo" }
          div(class: "mt-4 w-1/2") do
            span { "Read more on " }
            a(class: "underline text-blue-800", href: "https://www.example.com/docs") { "the documentation site" }
            span { ", or don't." }
          end
        end
      end
    end

    # Line heights: each relative leading on a wrapped paragraph, a fixed one,
    # and one inherited from a div.
    class LeadingSample < Bandoola::View
      PARAGRAPH = "The quick brown fox jumps over the lazy dog, again and again.".freeze

      def view_template
        div(class: "p-4") do
          %w[none tight snug normal relaxed loose 6].each do |leading|
            div(class: "w-1/2 mb-2 border-1") do
              text(class: "text-sm leading-#{leading}") { "leading-#{leading}: #{PARAGRAPH}" }
            end
          end
          div(class: "w-1/2 leading-loose border-1") do
            span(class: "text-sm") { "Inherited from the div, " }
            span(class: "text-sm font-bold") { "spans included, across several wrapped lines of text." }
          end
        end
      end
    end

    # The font-size scale, from text-xs up through the larger steps.
    class TextSizeSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          %w[xs sm base lg xl 2xl 3xl 4xl 5xl].each do |size|
            text(class: "text-#{size}") { "text-#{size}: Sphinx of black quartz" }
          end
        end
      end
    end

    # Two embedded fonts in one document, each used for the scripts it covers:
    # Roboto for Latin/Cyrillic/Greek, Gowun Dodum for Hangul (which Roboto lacks).
    class UnicodeSample < Bandoola::View
      register_font :roboto, File.expand_path("../fixtures/roboto.ttf", __dir__)
      register_font :gowun, File.expand_path("../fixtures/gowun.ttf", __dir__)

      def view_template
        div(class: "p-4") do
          div(class: "font-roboto") do
            text { "Swedish: Räksmörgås på Åland" }
            text(class: "mt-2") { "Cyrillic: Привет мир" }
            text(class: "mt-2") { "Greek: Καλημέρα κόσμε" }
            text(class: "mt-2") { "Accents: café, jalapeño, naïve, Zürich" }
          end
          text(class: "font-gowun mt-2") { "Korean: 안녕하세요" }
        end
      end
    end

    # A square page with no margins: the geometry overrides make the page
    # 480x480, and margin 0 lets the content run clear to the edges. The outer
    # div uses h-full to fill the whole page with a background.
    class SquareSample < Bandoola::View
      SIDE = 480

      def width = SIDE
      def height = SIDE
      def margin = 0

      def view_template
        div(class: "bg-slate-800 h-full p-8") do
          text(class: "text-white") { "480 x 480, no margins" }
          div(class: "bg-cyan-300 border-2 border-white p-4 mt-4") do
            text(class: "text-slate-900") { "content runs edge to edge" }
          end
        end
      end
    end

    # Paragraphs that wrap to their box width: the same text in a full-width
    # column, a half-width column, and a narrow column.
    class WrapSample < Bandoola::View
      register_font :roboto, File.expand_path("../fixtures/roboto.ttf", __dir__)

      TEXT = "Bandoola measures each word and breaks lines to fit the box it is in, " \
             "so a paragraph reflows when the column gets narrower. Embedded fonts use " \
             "their own glyph widths; the standard fonts use Adobe's metrics.".freeze

      def view_template
        div(class: "p-4") do
          text(class: "font-bold mb-2") { "Text wrapping" }
          div(class: "w-full border-1 p-2 mb-2") { text { TEXT } }
          div(class: "w-1/2 border-1 p-2 mb-2") { text { TEXT } }
          div(class: "w-1/4 border-1 p-2 mb-2 font-roboto") { text { "#{TEXT} (Roboto)" } }
        end
      end
    end

    # text-left / text-center / text-right alignment within a box.
    class AlignSample < Bandoola::View
      def view_template
        div(class: "p-4") do
          div(class: "border-1 p-2 mb-2") { text(class: "text-left") { "Left-aligned (the default)" } }
          div(class: "border-1 p-2 mb-2") { text(class: "text-center") { "Centered in its box" } }
          div(class: "border-1 p-2 mb-2") { text(class: "text-right") { "Right-aligned" } }
          div(class: "border-1 p-2") do
            text(class: "text-center") do
              "Alignment also applies to each line of a wrapped paragraph, so this " \
                "longer run of centered text stays centered as it breaks across lines."
            end
          end
        end
      end
    end

    # A multi-page document: a header and a numbered footer repeat on every
    # page, and the body has enough rows to flow onto a second page.
    class MultiPageSample < Bandoola::View
      def header
        div(class: "my-4 p-2 border-1 border-slate-300") do
          text(class: "text-xl font-bold") { "Bandoola Monthly" }
        end
      end

      def footer
        # my-4 gives the footer air above and below it.
        div(class: "my-4 p-2 border-1 border-slate-300") do
          text(class: "text-sm text-slate-500") { "Page #{page_number} of #{page_count} · bandoola" }
        end
      end

      def view_template
        30.times do |i|
          div(class: "p-4 mb-2 border-1 rounded bg-slate-50") do
            text(class: "font-semibold") { "Item ##{i + 1}" }
            text(class: "text-sm text-slate-600 mt-1") { "The quick brown fox jumps over the lazy dog." }
          end
        end
      end
    end

    SAMPLES = {
      "hello.pdf" => HelloSample,
      "fonts.pdf" => FontSample,
      "weights.pdf" => WeightSample,
      "spans.pdf" => SpanSample,
      "links.pdf" => LinkSample,
      "leading.pdf" => LeadingSample,
      "text-sizes.pdf" => TextSizeSample,
      "unicode.pdf" => UnicodeSample,
      "wrapping.pdf" => WrapSample,
      "align.pdf" => AlignSample,
      "multi-page.pdf" => MultiPageSample,
      "square.pdf" => SquareSample,
      "rounded.pdf" => RoundedSample,
      "padding.pdf" => PaddingSample,
      "grid.pdf" => GridSample,
      "margins.pdf" => MarginSample,
      "heights.pdf" => HeightSample,
      "borders.pdf" => BorderSample,
      "colors.pdf" => ColorSample,
      "logo.pdf" => LogoSample,
      "photo.pdf" => PhotoSample
    }.freeze

    def setup
      FileUtils.mkdir_p(OUTPUT_DIR)
    end

    SAMPLES.each do |filename, view_class|
      define_method(:"test_writes_#{filename.sub(".pdf", "")}_sample") do
        path = File.join(OUTPUT_DIR, filename)
        view = view_class.new
        view.render
        view.write(path)

        contents = File.binread(path)
        assert contents.start_with?("%PDF-1.4"), "#{filename} should be a valid PDF"
        assert_operator File.size(path), :>, 0, "#{filename} should not be empty"
      end
    end
  end
end
