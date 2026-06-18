require "test_helper"

module Bandoola
  class TestSvg < Minitest::Test
    def test_three_digit_hex_fill_expands_to_full_channels
      source = <<~SVG
        <svg viewBox="0 0 10 10">
          <path fill="#fff" d="M0 0 L10 10 Z"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      # #fff expands to #ffffff => white (1 1 1) rather than crashing.
      assert_includes ops, "1 1 1 rg\n"
    end

    def test_three_digit_hex_channels_each_double
      source = <<~SVG
        <svg viewBox="0 0 10 10">
          <path fill="#abc" d="M0 0 L10 10 Z"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      # #abc => #aabbcc: aa=170, bb=187, cc=204, each over 255.
      red = format("%.3f", 170 / 255.0).sub(/\.?0+\z/, "")
      green = format("%.3f", 187 / 255.0).sub(/\.?0+\z/, "")
      blue = format("%.3f", 204 / 255.0).sub(/\.?0+\z/, "")
      assert_includes ops, "#{red} #{green} #{blue} rg\n"
    end

    def test_six_digit_hex_still_works
      source = <<~SVG
        <svg viewBox="0 0 10 10">
          <path fill="#193E4F" d="M0 0 L10 10 Z"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      red = format("%.3f", 0x19 / 255.0).sub(/\.?0+\z/, "")
      green = format("%.3f", 0x3E / 255.0).sub(/\.?0+\z/, "")
      blue = format("%.3f", 0x4F / 255.0).sub(/\.?0+\z/, "")
      assert_includes ops, "#{red} #{green} #{blue} rg\n"
    end

    def test_paths_inside_mask_are_not_rendered
      source = <<~SVG
        <svg viewBox="0 0 10 10">
          <mask id="m">
            <rect fill="#fff" width="10" height="10"/>
            <path fill="#000" d="M1 1 L2 2 Z"/>
          </mask>
          <path fill="#193E4F" d="M0 0 L10 10 Z" mask="url(#m)"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      # Only the visible path outside the mask is painted (one fill).
      assert_equal 1, ops.scan(" rg\n").length
      red = format("%.3f", 0x19 / 255.0).sub(/\.?0+\z/, "")
      assert_includes ops, "#{red} "
    end

    def test_mask_on_path_clips_the_fill
      source = <<~SVG
        <svg viewBox="0 0 10 10">
          <mask id="m"><rect fill="#fff" width="10" height="10"/></mask>
          <path fill="#193E4F" d="M0 0 L10 10 Z" mask="url(#m)"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      # The mask's rect is emitted as a clip (W*) before the fill, and the
      # rect is converted into a closed path.
      assert_includes ops, "W* n\n"
      assert_includes ops, "10 10 l\n"
      assert ops.index("W* n\n") < ops.index(" rg\n")
    end

    def test_group_mask_clips_contained_paths
      source = <<~SVG
        <svg width="41" height="36">
          <mask id="a"><path d="M0 0h41v36H0V0Z" fill="#fff"/></mask>
          <g mask="url(#a)"><path fill="#FFFCE5" d="M0 0 L10 10 Z"/></g>
          <path fill="#193E4F" d="M0 0 L5 5 Z"/>
        </svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 36, 41, 36)

      # The grouped path inherits the group's mask as a clip; the standalone
      # path outside the group does not. Two visible fills, mask path excluded.
      assert_equal 1, ops.scan("W* n\n").length
      assert_equal 2, ops.scan(" rg\n").length
      # The mask rectangle geometry becomes the clip.
      assert_includes ops, "41 36 l\n"
    end

    def test_unmasked_path_has_no_clip
      source = <<~SVG
        <svg viewBox="0 0 10 10"><path fill="#000" d="M0 0 L10 10 Z"/></svg>
      SVG

      ops = Svg.new(source).to_pdf(0, 10, 10, 10)

      refute_includes ops, "W* n\n"
      assert_equal 1, ops.scan("q\n").length # only the outer save-state
    end

    LOGO = File.expand_path("../fixtures/logo.svg", __dir__)

    def test_logo_fixture_renders_with_mask
      svg = Svg.load(LOGO)
      ops = svg.to_pdf(0, 36, 176, 36)

      assert_equal 176.0, svg.view_width
      assert_equal 36.0, svg.view_height
      # The <g mask="url(#a)"> wrapper turns into a clip around its path; the
      # two visible paths paint, the mask's own path does not.
      assert_includes ops, "W* n\n"
      assert_equal 2, ops.scan(" rg\n").length
    end
  end
end
