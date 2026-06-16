require "test_helper"

module Bandoola
  class TestImage < Minitest::Test
    FIXTURE = File.expand_path("../fixtures/bankid.svg", __dir__)
    JPEG = File.expand_path("../fixtures/sven-bender.jpg", __dir__)

    class LogoView < Bandoola::View
      def view_template
        img(src: FIXTURE, class: "w-16")
      end
    end

    class PhotoView < Bandoola::View
      def view_template
        img(src: JPEG, class: "w-48")
      end
    end

    class RoundedPhotoView < Bandoola::View
      def view_template
        img(src: JPEG, class: "w-48 rounded-2xl")
      end
    end

    def test_img_paints_the_svg_paths
      view = LogoView.new
      view.render

      # The SVG is mapped into place with a `cm` transform and its filled paths
      # become PDF path operators.
      assert_includes view.contents, " cm\n"
      assert_includes view.contents, " rg\n"  # fill color
      assert_includes view.contents, " m\n"   # moveto
      assert_includes view.contents, " c\n"   # curveto
      assert_includes view.contents, "\nf\n"  # fill
    end

    def test_svg_renders_independently_of_view
      svg = Bandoola::Svg.load(FIXTURE)

      assert_equal 96.0, svg.view_width
      assert_equal 91.0, svg.view_height
      ops = svg.to_pdf(0, 100, 96, 91)
      assert ops.start_with?("q\n")
      assert ops.end_with?("Q\n")
    end

    def test_jpeg_reads_its_dimensions
      jpeg = Bandoola::Jpeg.load(JPEG)

      assert_equal 744, jpeg.width
      assert_equal 744, jpeg.height
      assert_in_delta 1.0, jpeg.aspect, 0.0001
    end

    def test_jpeg_embeds_as_an_image_xobject
      view = PhotoView.new
      view.render

      # The page references the image and draws it with Do; the JPEG bytes are
      # embedded verbatim under the DCTDecode filter.
      assert_includes view.contents, "/Im1 Do"
      assert_match(%r{/XObject << /Im1 \d+ 0 R >>}, view.contents)
      assert_includes view.contents, "/Filter /DCTDecode"
      assert_includes view.contents, "/ColorSpace /DeviceRGB"
      # The raw JPEG bytes survive into the stream (SOI marker FFD8).
      assert_includes view.contents, "\xFF\xD8".b
    end

    def test_rounded_class_clips_the_image_to_a_rounded_rectangle
      view = RoundedPhotoView.new
      view.render

      # A rounded clip path (W n) wraps the image draw; four Bézier corners.
      assert_includes view.contents, "W n\n"
      assert_equal 4, view.contents.scan(" c\n").length
      assert_includes view.contents, "/Im1 Do"
    end
  end
end
